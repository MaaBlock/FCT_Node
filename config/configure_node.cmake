if(ANDROID)
    set(_FCT_NODE_DEFAULT_FETCH_PREBUILT ON)
else()
    set(_FCT_NODE_DEFAULT_FETCH_PREBUILT OFF)
endif()

option(FCT_NODE_BUILD_FROM_SOURCE "Build Node.js (libnode) from source via FetchContent" OFF)
option(FCT_NODE_FETCH_PREBUILT "Fetch prebuilt Node.js (libnode) binary and headers via FetchContent" ${_FCT_NODE_DEFAULT_FETCH_PREBUILT})
set(FCT_NODE_GIT_REPO "https://github.com/MaaBlock/node.git" CACHE STRING "Node.js Git repository")
set(FCT_NODE_GIT_TAG "fct-build" CACHE STRING "Node.js Git branch or tag to build")
set(FCT_NODE_RELEASE_TAG "fct-prebuilt" CACHE STRING "GitHub Release tag for prebuilt libnode packages")

if(FCT_NODE_BUILD_FROM_SOURCE)
    include(FetchContent)
    include(ExternalProject)
    include(ProcessorCount)
    ProcessorCount(NPROC)
    if(NPROC EQUAL 0)
        set(NPROC 4)
    endif()

    set(NODE_SOURCE_DIR "${CMAKE_BINARY_DIR}/_deps/node-src")
    message(STATUS "[FCT_Node] Fetching Node.js source (${FCT_NODE_GIT_TAG}) from ${FCT_NODE_GIT_REPO}...")

    FetchContent_Declare(
        nodejs_src
        GIT_REPOSITORY ${FCT_NODE_GIT_REPO}
        GIT_TAG        ${FCT_NODE_GIT_TAG}
        GIT_SHALLOW    TRUE
        SOURCE_DIR     "${NODE_SOURCE_DIR}"
    )
    FetchContent_GetProperties(nodejs_src)
    if(NOT nodejs_src_POPULATED)
        FetchContent_Populate(nodejs_src)
    endif()

    set(NODE_INCLUDE_DIR "${NODE_SOURCE_DIR}/src")
    set(V8_INCLUDE_DIR "${NODE_SOURCE_DIR}/deps/v8/include")
    set(UV_INCLUDE_DIR "${NODE_SOURCE_DIR}/deps/uv/include")
    set(NODE_LIB_DIR "${NODE_SOURCE_DIR}/out/Release")
    set(NODE_DEPS_LIB_DIR "")

    if(WIN32)
        set(NODE_BUILD_LIB "${NODE_LIB_DIR}/libnode.lib")
        set(NODE_BUILD_SHARED "${NODE_LIB_DIR}/libnode.dll")
        ExternalProject_Add(
            nodejs_build
            SOURCE_DIR "${NODE_SOURCE_DIR}"
            CONFIGURE_COMMAND ""
            BUILD_IN_SOURCE 1
            BUILD_COMMAND cmd /c "vcbuild.bat dll release x64"
            INSTALL_COMMAND ""
            BUILD_BYPRODUCTS "${NODE_BUILD_LIB}" "${NODE_BUILD_SHARED}"
            USES_TERMINAL_BUILD TRUE
        )
        set(NODE_LIBRARY_NAME "${NODE_BUILD_LIB}")
    elseif(ANDROID)
        set(NODE_BUILD_SHARED "${NODE_LIB_DIR}/libnode.so")
        ExternalProject_Add(
            nodejs_build
            SOURCE_DIR "${NODE_SOURCE_DIR}"
            BUILD_IN_SOURCE 1
            CONFIGURE_COMMAND ./android-configure "${CMAKE_ANDROID_NDK}" "${ANDROID_PLATFORM_LEVEL}" arm64 --shared --without-intl
            BUILD_COMMAND make -j${NPROC}
            INSTALL_COMMAND ""
            BUILD_BYPRODUCTS "${NODE_BUILD_SHARED}"
            USES_TERMINAL_CONFIGURE TRUE
            USES_TERMINAL_BUILD TRUE
        )
        set(NODE_LIBRARY_NAME "${NODE_BUILD_SHARED}")
    elseif(UNIX AND NOT APPLE)
        set(NODE_BUILD_SHARED "${NODE_LIB_DIR}/libnode.so")
        ExternalProject_Add(
            nodejs_build
            SOURCE_DIR "${NODE_SOURCE_DIR}"
            BUILD_IN_SOURCE 1
            CONFIGURE_COMMAND ./configure --shared --ninja
            BUILD_COMMAND ninja -C out/Release libnode
            INSTALL_COMMAND bash -c "SO_FILE=$(find '${NODE_SOURCE_DIR}/out/Release' -maxdepth 2 -name 'libnode.so.*' | head -n 1) && if [ -n \"$SO_FILE\" ]; then cp -f \"$SO_FILE\" '${NODE_LIB_DIR}/' && ln -sf \"$(basename $SO_FILE)\" '${NODE_BUILD_SHARED}'; fi"
            BUILD_BYPRODUCTS "${NODE_BUILD_SHARED}"
            USES_TERMINAL_CONFIGURE TRUE
            USES_TERMINAL_BUILD TRUE
        )
        set(NODE_LIBRARY_NAME "${NODE_BUILD_SHARED}")
    endif()

    add_library(nodejs_deps INTERFACE)
    if(TARGET nodejs_build)
        add_dependencies(nodejs_deps nodejs_build)
    endif()
    target_include_directories(nodejs_deps INTERFACE
        ${NODE_INCLUDE_DIR}
        ${V8_INCLUDE_DIR}
        ${UV_INCLUDE_DIR}
    )
    target_link_directories(nodejs_deps INTERFACE ${NODE_LIB_DIR})
    target_link_libraries(nodejs_deps INTERFACE ${NODE_LIBRARY_NAME})

elseif(FCT_NODE_FETCH_PREBUILT)
    include(FetchContent)

    if(ANDROID)
        if(CMAKE_ANDROID_ARCH_ABI)
            set(NODE_ANDROID_ABI "${CMAKE_ANDROID_ARCH_ABI}")
        else()
            set(NODE_ANDROID_ABI "arm64-v8a")
        endif()
        set(_PREBUILT_FILENAME "libnode-android-${NODE_ANDROID_ABI}.zip")
    elseif(WIN32)
        set(_PREBUILT_FILENAME "libnode-windows-x64.zip")
    elseif(UNIX AND NOT APPLE)
        set(_PREBUILT_FILENAME "libnode-linux-x64.zip")
    else()
        message(FATAL_ERROR "Unsupported platform for FCT_NODE_FETCH_PREBUILT")
    endif()

    set(_DEFAULT_PREBUILT_URL "https://github.com/MaaBlock/node/releases/download/${FCT_NODE_RELEASE_TAG}/${_PREBUILT_FILENAME}")
    set(FCT_NODE_PREBUILT_URL "${_DEFAULT_PREBUILT_URL}" CACHE STRING "URL for prebuilt libnode archive")

    get_filename_component(_FCT_NODE_ROOT_DIR "${CMAKE_CURRENT_LIST_DIR}/.." ABSOLUTE)
    set(_FCT_NODE_CACHE_DIR "${_FCT_NODE_ROOT_DIR}/.cache")
    set(_LOCAL_PREBUILT_ARCHIVE "${_FCT_NODE_CACHE_DIR}/${_PREBUILT_FILENAME}")

    if(NOT EXISTS "${_LOCAL_PREBUILT_ARCHIVE}")
        file(MAKE_DIRECTORY "${_FCT_NODE_CACHE_DIR}")
        message(STATUS "[FCT_Node] Downloading prebuilt libnode from ${FCT_NODE_PREBUILT_URL}...")
        find_program(_FCT_CURL_EXE curl)
        if(_FCT_CURL_EXE)
            execute_process(
                COMMAND "${_FCT_CURL_EXE}" -fL --http1.1 --speed-limit 10240 --speed-time 10 --retry 10 --retry-delay 2 -C - -o "${_LOCAL_PREBUILT_ARCHIVE}.part" "${FCT_NODE_PREBUILT_URL}"
                RESULT_VARIABLE _CURL_RESULT
            )
            if(_CURL_RESULT EQUAL 0 AND EXISTS "${_LOCAL_PREBUILT_ARCHIVE}.part")
                file(RENAME "${_LOCAL_PREBUILT_ARCHIVE}.part" "${_LOCAL_PREBUILT_ARCHIVE}")
            else()
                message(FATAL_ERROR "[FCT_Node] Failed to download ${FCT_NODE_PREBUILT_URL} via curl (exit code: ${_CURL_RESULT})")
            endif()
        else()
            file(DOWNLOAD "${FCT_NODE_PREBUILT_URL}" "${_LOCAL_PREBUILT_ARCHIVE}" SHOW_PROGRESS STATUS _DL_STATUS)
            list(GET _DL_STATUS 0 _DL_CODE)
            if(NOT _DL_CODE EQUAL 0)
                file(REMOVE "${_LOCAL_PREBUILT_ARCHIVE}")
                message(FATAL_ERROR "[FCT_Node] Failed to download ${FCT_NODE_PREBUILT_URL}: ${_DL_STATUS}")
            endif()
        endif()
    else()
        message(STATUS "[FCT_Node] Using cached prebuilt archive: ${_LOCAL_PREBUILT_ARCHIVE}")
    endif()

    if(CMAKE_VERSION VERSION_GREATER_EQUAL "3.24")
        FetchContent_Declare(
            libnode_prebuilt
            URL "${_LOCAL_PREBUILT_ARCHIVE}"
            DOWNLOAD_EXTRACT_TIMESTAMP TRUE
        )
    else()
        FetchContent_Declare(
            libnode_prebuilt
            URL "${_LOCAL_PREBUILT_ARCHIVE}"
        )
    endif()
    FetchContent_GetProperties(libnode_prebuilt)
    if(NOT libnode_prebuilt_POPULATED)
        FetchContent_Populate(libnode_prebuilt)
    endif()

    set(NODE_ROOT "${libnode_prebuilt_SOURCE_DIR}")
    set(NODE_INCLUDE_DIR "${NODE_ROOT}/src")
    set(V8_INCLUDE_DIR "${NODE_ROOT}/deps/v8/include")
    set(UV_INCLUDE_DIR "${NODE_ROOT}/deps/uv/include")
    set(NODE_DEPS_LIB_DIR "")

    if(ANDROID)
        set(NODE_LIB_DIR "${NODE_ROOT}/Android/lib/${NODE_ANDROID_ABI}")
        set(NODE_LIBRARY_NAME "node")
        if(EXISTS "${NODE_LIB_DIR}/libnode.so")
            set(_ANDROID_JNILIBS_OUT "${_FCT_NODE_CACHE_DIR}/jniLibs/${NODE_ANDROID_ABI}")
            file(MAKE_DIRECTORY "${_ANDROID_JNILIBS_OUT}")
            file(COPY_FILE
                "${NODE_LIB_DIR}/libnode.so"
                "${_ANDROID_JNILIBS_OUT}/libnode.so"
                ONLY_IF_DIFFERENT
            )
            message(STATUS "[FCT_Node] Staged libnode.so to ${_ANDROID_JNILIBS_OUT}/libnode.so")
        endif()
    elseif(WIN32)
        set(NODE_LIB_DIR "${NODE_ROOT}/Win/bin/Release")
        set(NODE_LIBRARY_NAME "libnode.lib")
    elseif(UNIX AND NOT APPLE)
        set(NODE_LIB_DIR "${NODE_ROOT}/Linux/lib/Release")
        set(NODE_LIBRARY_NAME "node")
    endif()

    add_library(nodejs_deps INTERFACE)
    target_include_directories(nodejs_deps INTERFACE
        ${NODE_INCLUDE_DIR}
        ${V8_INCLUDE_DIR}
        ${UV_INCLUDE_DIR}
    )
    target_link_directories(nodejs_deps INTERFACE ${NODE_LIB_DIR})
    target_link_libraries(nodejs_deps INTERFACE ${NODE_LIBRARY_NAME})

else()
    add_subdirectory(node)
endif()
