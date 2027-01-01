# CMake for luaexpat
# ------------------------------------------------------------------------------
# Part of OneLuaPro, not of the original lunarmodules/luaexpat.
#
# Basic instructions for out-of-source build
# ------------------------------------------
# mkdir build && cd build
# cmake .. -DLUA_HINTS=<prefix> -DCMAKE_INSTALL_PREFIX=<prefix>
# cmake --build . --config Release
# cmake --install . --config Release
#
# LUA_HINTS is the installation prefix of both liblua and the static library of
# expat. expat may also be in another place, see EXPAT_HINTS.

# ------------------------------------------------------------------------------
# General definitions
cmake_minimum_required(VERSION 3.23 FATAL_ERROR)

# ------------------------------------------------------------------------------
# find liblua installation and version info
if(NOT LUA_HINTS)
  if(WIN32)
    set(LUA_HINTS "c:/Apps")
  endif()
endif()
find_package(liblua REQUIRED CONFIG HINTS ${LUA_HINTS})
if(liblua_FOUND)
  message(STATUS "liblua version        : ${liblua_VERSION}")
  message(STATUS "liblua install prefix : ${LIBLUA_INSTALLDIR}")
  message(STATUS "liblua include dir    : ${LIBLUA_INCLUDEDIR}")
  message(STATUS "liblua lib dir        : ${LIBLUA_LIBDIR}")
else()
  message(FATAL_ERROR "Unable to find liblua version ${liblua_VERSION}.")
endif()
# Note: liblua_VERSION is set by find_package() directly. LIBLUA_INSTALLDIR,
# LIBLUA_INCLUDEDIR and LIBLUA_LIBDIR are set by libluaConfigVersion.cmake in
# <prefix>/share/cmake/liblua.

# ------------------------------------------------------------------------------
# Installation prefix directory - automatically set from find_package()
# Needs to be defined before project definition statement - for whatever reason
if(NOT CMAKE_INSTALL_PREFIX)
  set(CMAKE_INSTALL_PREFIX ${LIBLUA_INSTALLDIR})
endif()

# ------------------------------------------------------------------------------
# Build type - also before project definition statement, which sets it to Debug
# for compilers like MSVC. Visual Studio generators ignore this setting.
if(NOT CMAKE_BUILD_TYPE)
  set(CMAKE_BUILD_TYPE Release CACHE STRING "Build type" FORCE)
endif()

# ------------------------------------------------------------------------------
# Project definition
project(luaexpat LANGUAGES C)

# ------------------------------------------------------------------------------
# Other settings
set(CMAKE_VERBOSE_MAKEFILE ON)

# ------------------------------------------------------------------------------
# Setup GNU-alike installation directories
include(GNUInstallDirs)
set(CMAKE_ARCHIVE_OUTPUT_DIRECTORY ${PROJECT_BINARY_DIR}/${CMAKE_INSTALL_LIBDIR})
set(CMAKE_LIBRARY_OUTPUT_DIRECTORY ${PROJECT_BINARY_DIR}/${CMAKE_INSTALL_LIBDIR})
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY ${PROJECT_BINARY_DIR}/${CMAKE_INSTALL_BINDIR})
set(INSTALL_LIBDIR
  ${CMAKE_INSTALL_LIBDIR} CACHE PATH "Installation directory for libraries")
set(INSTALL_DOCDIR
  ${CMAKE_INSTALL_DOCDIR} CACHE PATH "Installation directory for documentation")
set(INSTALL_DATAROOTDIR
  ${CMAKE_INSTALL_DATAROOTDIR} CACHE PATH "Installation directory for data")
# Lua-specific installation dirs
set(INSTALL_TOP_CDIR
  ${INSTALL_LIBDIR}/lua/${liblua_VERSION_MAJOR}.${liblua_VERSION_MINOR})
set(INSTALL_TOP_LDIR
  ${INSTALL_DATAROOTDIR}/lua/${liblua_VERSION_MAJOR}.${liblua_VERSION_MINOR})

# ------------------------------------------------------------------------------
# Version info from src/lxplib.h
file(STRINGS src/lxplib.h LUAEXPAT_VERSION
  REGEX "^#define LuaExpatVersion" LIMIT_COUNT 1)
string(REGEX MATCH "[0-9]+(\\.[0-9]+)+" LUAEXPAT_VERSION "${LUAEXPAT_VERSION}")
if(NOT LUAEXPAT_VERSION)
  message(FATAL_ERROR "No version found in src/lxplib.h.")
endif()
message(STATUS "luaexpat version      : ${LUAEXPAT_VERSION}")

# ------------------------------------------------------------------------------
# find expat. Its CMake package knows the name of the library, which depends on
# the C runtime and the build type (e.g. libexpatMT.lib).
if(NOT EXPAT_HINTS)
  set(EXPAT_HINTS ${LUA_HINTS})
endif()
find_package(expat 2.4 REQUIRED CONFIG HINTS ${EXPAT_HINTS})
message(STATUS "expat version         : ${expat_VERSION}")

# ------------------------------------------------------------------------------
# lxp DLL
add_library(lxp SHARED)
# setup lua include directory
target_include_directories(lxp PRIVATE ${LIBLUA_INCLUDEDIR})
# platform-independent sources
target_sources(lxp PRIVATE src/lxplib.c src/lxplib.h)
# setup platform-specific sources, compile and linker options
if(WIN32 AND NOT MinGW)
  # Important definitions for DLL and symbol export. XML_STATIC: expat is a
  # static library.
  target_compile_definitions(lxp PRIVATE
    LUA_BUILD_AS_DLL LUA_LIB
    _WINDLL _WIN32 _CRT_SECURE_NO_WARNINGS
    XML_STATIC
  )
  # set deviating library output name
  set_target_properties(lxp PROPERTIES PREFIX "")
  target_link_directories(lxp PRIVATE ${LIBLUA_LIBDIR})
  target_link_libraries(lxp PRIVATE liblua expat::expat)
else()
  message(FATAL_ERROR "Not yet fully implemented.")
endif()

# ------------------------------------------------------------------------------
# Install DLL, Lua modules and test suite
install(TARGETS lxp RUNTIME DESTINATION ${INSTALL_TOP_CDIR})
install(DIRECTORY src/lxp DESTINATION ${INSTALL_TOP_LDIR}
  FILES_MATCHING PATTERN "*.lua")
install(DIRECTORY spec DESTINATION ${INSTALL_DOCDIR})
