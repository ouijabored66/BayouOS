# BayouOS "bayousignin" Calamares view module, built out-of-tree
# against the installed Calamares (CalamaresConfig.cmake).
cmake_minimum_required(VERSION 3.16)
project(bayousignin LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
include(GNUInstallDirs)
# CalamaresConfig.cmake 3.4.2 looks for "kf6::" deps but its targets link
# "KF6::CoreAddons", so that target must exist before it is loaded.
find_package(KF6CoreAddons REQUIRED)
find_package(Calamares 3.3 REQUIRED NO_MODULE)
find_package(${qtname} CONFIG REQUIRED Core Gui Widgets)

add_compile_options(-Wall -Wextra)
include_directories(${CMAKE_CURRENT_SOURCE_DIR}/..)

calamares_add_plugin(bayousignin
    TYPE viewmodule
    EXPORT_MACRO PLUGINDLLEXPORT_PRO
    SOURCES
        SigninViewStep.cpp
        SigninJob.cpp
        ${CMAKE_CURRENT_SOURCE_DIR}/../pinhash.c
    LINK_PRIVATE_LIBRARIES
        crypt
        ${qtname}::Widgets
    SHARED_LIB
)

option(BUILD_SMOKETEST "Build the offscreen plugin smoke test" OFF)
if(BUILD_SMOKETEST)
    add_executable(bayousignin-smoketest smoketest.cpp)
    target_link_libraries(bayousignin-smoketest PRIVATE Calamares::calamaresui ${qtname}::Widgets)
endif()
