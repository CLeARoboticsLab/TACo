cmake_minimum_required(VERSION 3.14)
project(taco VERSION 0.1.0 LANGUAGES CXX)

add_library(taco INTERFACE)
add_library(taco::taco ALIAS taco)
target_include_directories(taco INTERFACE
    $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/include>
    $<INSTALL_INTERFACE:include>)
target_compile_features(taco INTERFACE cxx_std_17)

option(TACO_BUILD_TESTS "Build TACo tests" ${PROJECT_IS_TOP_LEVEL})
option(TACO_BUILD_EXAMPLES "Build TACo examples" ${PROJECT_IS_TOP_LEVEL})

# Keep floating-point results bit-identical to the other language implementations.
if(CMAKE_CXX_COMPILER_ID MATCHES "GNU|Clang")
    set(TACO_FP_FLAGS -ffp-contract=off)
endif()

if(TACO_BUILD_TESTS)
    enable_testing()
    add_executable(taco_tests tests/test_taco.cpp)
    target_link_libraries(taco_tests PRIVATE taco::taco)
    target_compile_options(taco_tests PRIVATE ${TACO_FP_FLAGS})
    target_compile_definitions(taco_tests PRIVATE
        TACO_CONFORMANCE_FILE="${CMAKE_CURRENT_SOURCE_DIR}/../conformance/cases.txt")
    add_test(NAME taco_tests COMMAND taco_tests)
endif()

if(TACO_BUILD_EXAMPLES)
    add_executable(taco_example examples/example.cpp)
    target_link_libraries(taco_example PRIVATE taco::taco)
endif()

include(GNUInstallDirs)
install(DIRECTORY include/ DESTINATION ${CMAKE_INSTALL_INCLUDEDIR})
install(TARGETS taco EXPORT tacoTargets)
install(EXPORT tacoTargets NAMESPACE taco:: DESTINATION ${CMAKE_INSTALL_LIBDIR}/cmake/taco)
