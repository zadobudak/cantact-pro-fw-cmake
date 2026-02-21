# GS-USB Echo/ACK Fix — Detailed Change Notes

This document describes the firmware changes made to fix intermittent loss of echo (acknowledgement) frames on the USB Bulk IN endpoint, which caused the PC gs_usb driver to run out of TX slots and appear locked.

---

## 1. Problem Summary

- **Symptom:** The device sometimes failed to send echo frames back to the host. After a while the host driver stopped accepting new TX requests (“locked”).
- **Cause:** The PC gs_usb driver tracks each outstanding TX by `echo_id` and frees the slot only when the device echoes that frame back on Bulk IN. Missing echoes leave slots permanently occupied; when all slots are full, the driver cannot send more frames.

---

## 2. Root Causes Addressed

| Issue | Description |
|-------|-------------|
| **No USB IN flow control** | `APPTask()` called `usb_send()` in a tight loop. `USB_DeviceSendRequest()` allows only one outstanding transfer per endpoint; subsequent calls returned busy and the frames were dropped without retry. |
| **LIFO instead of FIFO** | The RX buffer was managed as a stack (single index: push at `index`, pop from `index-1`). Under load, the oldest echo frames were dropped first, which is the worst order for freeing host TX slots. |
| **No overflow protection** | `rx_enqueue()` and `rx_enqueue_echo()` did not check buffer full; sustained load could write past the buffer. |
| **usb_send() under DisableGlobalIRQ()** | `APPTask()` called `usb_send()` inside a critical section with interrupts disabled, which is undesirable for USB. |
| **Redundant OUT re-arm in BulkIn** | `USB_DeviceBulkIn()` was re-arming the Bulk OUT endpoint; `USB_DeviceBulkOut()` already does this. |

---

## 3. Files Modified

| File | Purpose of changes |
|------|--------------------|
| `usb_gs_usb/gs_usb_class.h` | Add `usb_can_send()` and `#include <stdbool.h>`. |
| `usb_gs_usb/gs_usb_class.c` | USB IN transfer flag, clear in BulkIn, set in `usb_send()`, remove OUT re-arm from BulkIn, zero-length packet via `usb_send()`. |
| `source/main.c` | FIFO queue (head/tail/count), overflow checks in enqueue, APPTask sends at most one frame per call when USB is idle, `usb_send()` outside critical section. |

---

## 4. Detailed Changes by File

### 4.1 `usb_gs_usb/gs_usb_class.h`

- **Added** `#include <stdbool.h>` for `bool` return type.
- **Added** declaration:
  ```c
  bool usb_can_send(void);
  ```
  Returns `true` when no Bulk IN transfer is in progress, so the application can send exactly one frame per call when the endpoint is ready.

---

### 4.2 `usb_gs_usb/gs_usb_class.c`

#### New state

- **Added** (after the existing bulk buffer variables):
  ```c
  /* Track whether an IN transfer is currently in progress. */
  static volatile uint8_t s_usbInTransferInProgress;
  ```
  Set to `1` when a send is started, cleared to `0` when the Bulk IN callback runs.

#### `USB_DeviceBulkIn()`

- **Start of callback:** Set `s_usbInTransferInProgress = 0U` so the application knows the previous IN transfer finished.
- **Zero-length packet case:** Replaced direct `USB_DeviceSendRequest(..., NULL, 0)` with `usb_send(NULL, 0)` so the flag is set for that transfer too and cleared when it completes.
- **Removed** the call to `USB_DeviceRecvRequest(handle, GSUSB_ENDPOINT_OUT, ...)` from this callback. The OUT endpoint is already re-armed in `USB_DeviceBulkOut()` after each received frame; the extra arm here was redundant.

#### `usb_send()`

- **Before** `USB_DeviceSendRequest(...)`: Set `s_usbInTransferInProgress = 1U`.
- Behaviour otherwise unchanged: still calls `USB_DeviceSendRequest(s_usb_can.deviceHandle, GSUSB_ENDPOINT_IN, buf, len)`.

#### New function

- **`bool usb_can_send(void)`**  
  Returns `(s_usbInTransferInProgress == 0U)`. Used by `APPTask()` to send only when the Bulk IN endpoint is idle.

---

### 4.3 `source/main.c`

#### Queue variables (replacing single index)

- **Removed:** `static uint32_t rx_frames_index;`
- **Added:**
  ```c
  static uint32_t rx_head;   /* next write index (producer) */
  static uint32_t rx_tail;   /* next read index (consumer) */
  static uint32_t rx_count;  /* number of frames in queue */
  ```
  Queue is a circular buffer of size `RX_FRAME_BUF_SIZE` (1000). Producers advance `rx_head` and increment `rx_count`; consumer advances `rx_tail` and decrements `rx_count`.

#### `APPTask()`

- **Old behaviour:** `while (rx_frames_index > 0)` loop: under IRQ disable, decrement index, then call `usb_send()` for that slot (and optionally zero-length), so multiple sends could be issued while the endpoint was still busy; only the first succeeded, rest were dropped.
- **New behaviour:**
  1. If `!usb_can_send()` then return (do not send while an IN transfer is in progress).
  2. Under a short critical section (`DisableGlobalIRQ` / `EnableGlobalIRQ`):
     - If `rx_count == 0`, return.
     - Copy the **oldest** frame from `rx_frames[rx_tail]` into a local `struct gs_host_frame frame`.
     - Advance: `rx_tail = (rx_tail + 1U) % RX_FRAME_BUF_SIZE`, `rx_count--`.
  3. **After** re-enabling interrupts, choose length (FD vs non-FD) and call `usb_send((uint8_t *)&frame, length)`.
- So: at most one frame is sent per `APPTask()` invocation, only when the endpoint is idle, and `usb_send()` is never called with IRQs disabled.

#### `rx_enqueue()` (CAN RX path)

- **Overflow check:** If `rx_count >= RX_FRAME_BUF_SIZE`, re-enable IRQs and return `-1` (frame dropped, no buffer overflow).
- **FIFO enqueue:** Write into `rx_frames[rx_head]`, then `rx_head = (rx_head + 1U) % RX_FRAME_BUF_SIZE`, `rx_count++`.
- All indexing uses `rx_head` (and previously a local `index` copy) instead of the old single `rx_frames_index`.

#### `rx_enqueue_echo()` (USB Bulk OUT path)

- **Overflow check:** Same as `rx_enqueue()`: if full, return `-1` and drop the echo frame.
- **FIFO enqueue:** `memcpy(&rx_frames[rx_head], frame, ...)`, then advance `rx_head` and `rx_count` as above.

---

## 5. New Data Flow (Echo Path)

1. Host sends a CAN TX frame on Bulk OUT.
2. `USB_DeviceBulkOut()` runs (ISR context): calls `can_send()`, then `rx_enqueue_echo(frame)` to push the echo into the FIFO, then re-arms Bulk OUT.
3. Main loop: `APPTask()` runs repeatedly.
   - If `usb_can_send()` is false, it returns (waits for current IN transfer to finish).
   - If the queue is empty, it returns.
   - Otherwise it dequeues the **oldest** frame (FIFO), leaves the critical section, and calls `usb_send()` once.
4. When the Bulk IN transfer completes, `USB_DeviceBulkIn()` runs: clears `s_usbInTransferInProgress`. If the transfer was a full packet (multiple of max packet size), it may call `usb_send(NULL, 0)` for the zero-length packet; that send also sets/clears the flag.
5. On the next `APPTask()` iteration, `usb_can_send()` is true again; if the queue is non-empty, the next oldest frame is sent.

No second frame is ever sent while the first is still in progress, so no echoes are dropped due to a busy endpoint. Echoes are delivered in FIFO order, matching the host’s expectation for freeing TX slots by `echo_id`.

---

## 6. Overflow Behaviour

- **`rx_enqueue()`:** If the queue is full (`rx_count >= RX_FRAME_BUF_SIZE`), the incoming CAN RX frame is dropped and the function returns `-1`. No out-of-bounds write occurs.
- **`rx_enqueue_echo()`:** Same: if full, the echo frame is dropped and the function returns `-1`. The host may see a missing echo for that TX; under normal load the queue should not fill if the main loop runs frequently.

Future work could add overflow counters or set `GS_CAN_FLAG_OVERFLOW` on a sent frame to inform the host of drops.

---

## 7. Constants and Types Unchanged

- `RX_FRAME_BUF_SIZE` (1000) in `main.h` — unchanged.
- `struct gs_host_frame`, `struct gs_host_frame_non_fd`, and gs_usb protocol — unchanged.
- Bulk endpoint addresses and packet sizes — unchanged.

---

## 8. Testing Suggestions

- **Echo ordering:** Send a burst of CAN TX frames from the host; verify that echo frames come back in the same order and that no `echo_id` is missing (e.g. with a small host-side test that tracks echo IDs).
- **Sustained load:** Run high TX and RX load (e.g. `candump` plus `cansend` in a loop); confirm the interface does not lock and that no duplicate or missing echo IDs appear.
- **Overflow (optional):** If possible, temporarily reduce `RX_FRAME_BUF_SIZE` or artificially delay the main loop to force queue full; confirm that the device does not crash and that overflow is handled by drop (and optionally that the host can detect missing echoes).

---

## 9. Summary Table

| Before | After |
|--------|--------|
| Multiple `usb_send()` per APPTask when queue had several frames | At most one `usb_send()` per APPTask; only when `usb_can_send()` is true |
| Second and later sends could fail (endpoint busy), frames dropped | No send unless endpoint is idle; no drops from busy endpoint |
| Single index → LIFO (newest sent first) | head/tail/count → FIFO (oldest sent first) |
| No full check → possible buffer overflow | Full check in both enqueues → drop and return -1 |
| `usb_send()` inside `DisableGlobalIRQ()` block | `usb_send()` called after `EnableGlobalIRQ()` |
| BulkIn re-armed Bulk OUT | BulkIn no longer re-arms OUT (only BulkOut does) |
| No way for app to know if IN is busy | `usb_can_send()` reports IN idle/busy |

---

*Document generated for the CANtact Pro firmware GS-USB echo/ACK fix.*
