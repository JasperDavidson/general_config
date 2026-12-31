#pragma once

#include <cstddef>

extern "C" cudaError_t cudaConfigureCall(dim3 grid_dim, dim3 block_dim,
                                          std::size_t shared_memory = 0,
                                          cudaStream_t stream = nullptr);
extern "C" cudaError_t cudaSetupArgument(const void *argument, std::size_t size,
                                          std::size_t offset);
extern "C" cudaError_t cudaLaunch(const void *function);

// cuda_runtime.h only defines this for nvcc (__CUDACC__)
template <typename... ExpTypes, typename... ActTypes>
cudaError_t cudaLaunchKernelEx(const cudaLaunchConfig_t *config,
                               void (*kernel)(ExpTypes...), ActTypes &&...args);
