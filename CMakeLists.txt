# The following lines of boilerplate have to be in your project's CMakeLists
# in this exact order for cmake to work correctly

cmake_minimum_required(VERSION 3.16)
include($ENV{IDF_PATH}/tools/cmake/project.cmake)

# Load camera defaults first; IDF adds sdkconfig.defaults.<target> after
# the shared defaults so board-specific selections take precedence.
if(IDF_TARGET STREQUAL "esp32" OR IDF_TARGET STREQUAL "esp32s3")
    set(SDKCONFIG_DEFAULTS "sdkconfig.defaults.camera;sdkconfig.defaults")
endif()

project(xedge)
