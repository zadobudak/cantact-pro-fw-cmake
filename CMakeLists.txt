# CROSS COMPILER SETTING
set(CMAKE_SYSTEM_NAME Generic)
cmake_minimum_required(VERSION 3.10.0)

# THE VERSION NUMBER
SET (MCUXPRESSO_CMAKE_FORMAT_MAJOR_VERSION 2)
SET (MCUXPRESSO_CMAKE_FORMAT_MINOR_VERSION 0)

include(ide_overrides.cmake OPTIONAL)

if(CMAKE_SCRIPT_MODE_FILE)
  message("${MCUXPRESSO_CMAKE_FORMAT_MAJOR_VERSION}")
  return()
endif()

set(CMAKE_EXECUTABLE_LIBRARY_PREFIX)
set(CMAKE_EXECUTABLE_LIBRARY_SUFFIX)
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)

# CURRENT DIRECTORY
set(ProjDirPath ${CMAKE_CURRENT_SOURCE_DIR})

set(EXECUTABLE_OUTPUT_PATH ${CMAKE_BINARY_DIR}/output)
set(LIBRARY_OUTPUT_PATH ${CMAKE_BINARY_DIR}/output)

project(cantact_pro_fw)

enable_language(ASM)

set(MCUX_BUILD_TYPES debug release)

set(MCUX_SDK_PROJECT_NAME cantact_pro_fw.elf)

if (NOT DEFINED SdkRootDirPath)
    SET(SdkRootDirPath ${ProjDirPath}/sdk)
endif()

include(${ProjDirPath}/armgcc/flags.cmake)

include(${ProjDirPath}/armgcc/config.cmake)

add_executable(${MCUX_SDK_PROJECT_NAME} 
# Application source files
"${ProjDirPath}/source/main.c"
"${ProjDirPath}/source/can.c"
"${ProjDirPath}/source/can.h"
"${ProjDirPath}/source/gpio.c"
"${ProjDirPath}/source/gpio.h"
"${ProjDirPath}/source/usb_device_descriptor.c"
"${ProjDirPath}/source/usb_device_descriptor.h"
"${ProjDirPath}/source/usb_device_config.h"
"${ProjDirPath}/source/main.h"
"${ProjDirPath}/source/semihost_hardfault.c"

# Board configuration files
"${ProjDirPath}/board/pin_mux.c"
"${ProjDirPath}/board/pin_mux.h"
"${ProjDirPath}/board/board.c"
"${ProjDirPath}/board/board.h"
"${ProjDirPath}/board/clock_config.c"
"${ProjDirPath}/board/clock_config.h"
"${ProjDirPath}/board/peripherals.c"
"${ProjDirPath}/board/peripherals.h"

# Custom GS_USB class (module; not part of SDK)
"${ProjDirPath}/modules/gs_usb/gs_usb_class.c"
"${ProjDirPath}/modules/gs_usb/gs_usb_class.h"
"${ProjDirPath}/modules/gs_usb/gs_usb.h"

# Local startup with LPC boot ROM checksum fix
"${ProjDirPath}/source/startup_LPC54616.S"
)

set_source_files_properties("${ProjDirPath}/source/usb_device_config.h" PROPERTIES COMPONENT_CONFIG_FILE "middleware_usb_device_ip3511hs_config_header")
set_source_files_properties("${ProjDirPath}/source/startup_LPC54616.S" PROPERTIES COMPONENT_CONFIG_FILE "device_startup.LPC54616")

# Include SDK device library for LPC54616
include(${SdkRootDirPath}/devices/LPC54616/all_lib_device.cmake)

# Add application-specific include directories after SDK
target_include_directories(${MCUX_SDK_PROJECT_NAME} PRIVATE
    ${ProjDirPath}/source
    ${ProjDirPath}/board
    ${ProjDirPath}/modules/gs_usb
)

IF(NOT DEFINED TARGET_LINK_SYSTEM_LIBRARIES)  
    SET(TARGET_LINK_SYSTEM_LIBRARIES "-lm -lc -lgcc -lnosys")  
ENDIF()  

TARGET_LINK_LIBRARIES(${MCUX_SDK_PROJECT_NAME} PRIVATE -Wl,--start-group)

target_link_libraries(${MCUX_SDK_PROJECT_NAME} PRIVATE ${TARGET_LINK_SYSTEM_LIBRARIES})

TARGET_LINK_LIBRARIES(${MCUX_SDK_PROJECT_NAME} PRIVATE -Wl,--end-group)

ADD_CUSTOM_COMMAND(TARGET ${MCUX_SDK_PROJECT_NAME} POST_BUILD COMMAND ${CMAKE_OBJCOPY}
-Obinary ${EXECUTABLE_OUTPUT_PATH}/${MCUX_SDK_PROJECT_NAME} ${EXECUTABLE_OUTPUT_PATH}/firmware.bin)

ADD_CUSTOM_COMMAND(TARGET ${MCUX_SDK_PROJECT_NAME} POST_BUILD COMMAND python3
${ProjDirPath}/tools/lpc_checksum.py ${EXECUTABLE_OUTPUT_PATH}/firmware.bin)

ADD_CUSTOM_COMMAND(TARGET ${MCUX_SDK_PROJECT_NAME} POST_BUILD COMMAND ${CMAKE_COMMAND}
-E copy ${EXECUTABLE_OUTPUT_PATH}/firmware.bin ${ProjDirPath}/firmware.bin)

set_target_properties(${MCUX_SDK_PROJECT_NAME} PROPERTIES ADDITIONAL_CLEAN_FILES "output.map;${EXECUTABLE_OUTPUT_PATH}/firmware.bin;${ProjDirPath}/firmware.bin")

# wrap all libraries with -Wl,--start-group -Wl,--end-group to prevent link order issue
group_link_libraries()
