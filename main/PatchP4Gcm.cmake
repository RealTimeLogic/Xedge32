# IDF 6.1 P4 GCM initialization failures can leak earlier DMA allocations.
# Compile a corrected build copy; never change the installed SDK. Accept the
# exact local fix too, and require review when upstream changes this driver.
set(gcm_driver "$ENV{IDF_PATH}/components/mbedtls/port/aes/dma/esp_aes_dma_core.c")
file(SHA256 "${gcm_driver}" gcm_hash)
if(gcm_hash STREQUAL "29c2cd5abb0fa817282d0bc3b02bcde2e505ec405875ad7020ae7c1f0d3f963d")
    return()
endif()
if(NOT gcm_hash STREQUAL "e9d05275143c0d9e5d02193162f7401a9df0c6810d99a724f42e8beb01ddd52e")
    message(FATAL_ERROR "AES-GCM driver changed; review PatchP4Gcm.cmake or disable XEDGE_P4_HW_GCM")
endif()
find_package(Git REQUIRED)
set(gcm_copy_dir "${CMAKE_CURRENT_BINARY_DIR}/gcm_checked")
file(MAKE_DIRECTORY "${gcm_copy_dir}")
configure_file("${gcm_driver}" "${gcm_copy_dir}/esp_aes_dma_core.c" COPYONLY)
execute_process(COMMAND "${GIT_EXECUTABLE}" apply
    "${CMAKE_CURRENT_LIST_DIR}/P4GcmCleanup.patch"
    WORKING_DIRECTORY "${gcm_copy_dir}" RESULT_VARIABLE gcm_result
    ERROR_VARIABLE gcm_error)
if(NOT gcm_result EQUAL 0)
    message(FATAL_ERROR "AES-GCM cleanup patch failed: ${gcm_error}")
endif()
file(SHA256 "${gcm_copy_dir}/esp_aes_dma_core.c" gcm_hash)
if(NOT gcm_hash STREQUAL "29c2cd5abb0fa817282d0bc3b02bcde2e505ec405875ad7020ae7c1f0d3f963d")
    message(FATAL_ERROR "Unexpected AES-GCM cleanup patch result")
endif()
get_target_property(gcm_sources tfpsacrypto SOURCES)
list(FIND gcm_sources "${gcm_driver}" gcm_index)
if(gcm_index LESS 0)
    message(FATAL_ERROR "AES-GCM source registration changed; review PatchP4Gcm.cmake")
endif()
list(REMOVE_ITEM gcm_sources "${gcm_driver}")
set_property(TARGET tfpsacrypto PROPERTY SOURCES "${gcm_sources}")
target_sources(tfpsacrypto PRIVATE "${gcm_copy_dir}/esp_aes_dma_core.c")
