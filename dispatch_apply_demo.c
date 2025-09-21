/*
 * dispatch_apply 概念演示 - 纯 C 版本
 * 演示为什么 dispatch_apply 不需要频繁进出临界区
 */

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <pthread.h>
#include <time.h>
#include <sys/time.h>
#include <math.h>

// 模拟 dispatch_apply 的核心概念
typedef struct {
    size_t iterations;
    size_t current_index;
    pthread_mutex_t *mutex;
    int *shared_counter;
} dispatch_apply_context_t;

typedef void (*dispatch_apply_block_t)(size_t index);

// 简化的 dispatch_apply 实现
void simplified_dispatch_apply(size_t iterations, dispatch_apply_block_t block) {
    printf("=== dispatch_apply 执行开始 ===\n");
    printf("总迭代次数: %zu\n", iterations);
    
    // 获取系统 CPU 核心数
    long num_cores = sysconf(_SC_NPROCESSORS_ONLN);
    printf("系统 CPU 核心数: %ld\n", num_cores);
    
    // 计算每个线程处理的迭代次数
    size_t iterations_per_thread = (iterations + num_cores - 1) / num_cores;
    printf("每个线程处理迭代次数: %zu\n", iterations_per_thread);
    
    pthread_t *threads = malloc(sizeof(pthread_t) * num_cores);
    size_t thread_count = 0;
    
    // 创建线程处理任务
    for (size_t start = 0; start < iterations; start += iterations_per_thread) {
        size_t end = (start + iterations_per_thread > iterations) ? 
                     iterations : start + iterations_per_thread;
        
        // 定义线程参数结构体
        typedef struct {
            size_t start_index;
            size_t end_index;
            dispatch_apply_block_t block;
            size_t thread_id;
        } thread_args_t;
        
        thread_args_t *thread_args = malloc(sizeof(thread_args_t));
        
        thread_args->start_index = start;
        thread_args->end_index = end;
        thread_args->block = block;
        thread_args->thread_id = thread_count;
        
        // 创建线程函数
        void *thread_function(void *arg) {
            thread_args_t *args = (thread_args_t *)arg;
            
            printf("线程 %zu 开始处理索引 %zu 到 %zu\n", 
                   args->thread_id, args->start_index, args->end_index);
            
            // 执行任务块 - 这里不需要锁，因为每个线程处理不同的索引范围
            for (size_t i = args->start_index; i < args->end_index; i++) {
                args->block(i);
            }
            
            printf("线程 %zu 完成处理\n", args->thread_id);
            free(args);
            return NULL;
        }
        
        pthread_create(&threads[thread_count], NULL, thread_function, thread_args);
        thread_count++;
    }
    
    // 等待所有线程完成
    for (size_t i = 0; i < thread_count; i++) {
        pthread_join(threads[i], NULL);
    }
    
    free(threads);
    printf("=== dispatch_apply 执行完成 ===\n\n");
}

// 传统的需要频繁锁的方式
void traditional_approach_with_locks(size_t iterations) {
    printf("=== 传统方式（频繁进出临界区）===\n");
    
    struct timeval start, end;
    gettimeofday(&start, NULL);
    
    pthread_mutex_t mutex = PTHREAD_MUTEX_INITIALIZER;
    int shared_counter = 0;
    
    pthread_t *threads = malloc(sizeof(pthread_t) * iterations);
    
    // 定义传统方式的线程参数结构体
    typedef struct {
        size_t index;
        pthread_mutex_t *mutex;
        int *counter;
    } traditional_args_t;
    
    for (size_t i = 0; i < iterations; i++) {
        traditional_args_t *args = malloc(sizeof(traditional_args_t));
        
        args->index = i;
        args->mutex = &mutex;
        args->counter = &shared_counter;
        
        void *thread_function(void *arg) {
            traditional_args_t *args = (traditional_args_t *)arg;
            
            // 模拟一些工作
            usleep(1000); // 1ms
            
            // 频繁进出临界区
            pthread_mutex_lock(args->mutex);
            (*args->counter)++;
            printf("任务 %zu 完成，当前计数: %d\n", args->index, *args->counter);
            pthread_mutex_unlock(args->mutex);
            
            free(args);
            return NULL;
        }
        
        pthread_create(&threads[i], NULL, thread_function, args);
    }
    
    // 等待所有线程完成
    for (size_t i = 0; i < iterations; i++) {
        pthread_join(threads[i], NULL);
    }
    
    free(threads);
    pthread_mutex_destroy(&mutex);
    
    gettimeofday(&end, NULL);
    long seconds = end.tv_sec - start.tv_sec;
    long microseconds = end.tv_usec - start.tv_usec;
    double elapsed = seconds + microseconds * 1e-6;
    
    printf("传统方式总耗时: %.4f 秒\n", elapsed);
    printf("最终计数: %d\n\n", shared_counter);
}

// 使用 dispatch_apply 概念的方式
void dispatch_apply_approach(size_t iterations) {
    printf("=== dispatch_apply 方式（减少临界区访问）===\n");
    
    struct timeval start, end;
    gettimeofday(&start, NULL);
    
    int shared_counter = 0;
    pthread_mutex_t mutex = PTHREAD_MUTEX_INITIALIZER;
    
    // 定义任务块
    void task_block(size_t index) {
        // 模拟一些工作
        usleep(1000); // 1ms
        
        // 只在必要时访问临界区
        pthread_mutex_lock(&mutex);
        shared_counter++;
        printf("任务 %zu 完成，当前计数: %d\n", index, shared_counter);
        pthread_mutex_unlock(&mutex);
    }
    
    // 使用简化的 dispatch_apply
    simplified_dispatch_apply(iterations, task_block);
    
    pthread_mutex_destroy(&mutex);
    
    gettimeofday(&end, NULL);
    long seconds = end.tv_sec - start.tv_sec;
    long microseconds = end.tv_usec - start.tv_usec;
    double elapsed = seconds + microseconds * 1e-6;
    
    printf("dispatch_apply 方式总耗时: %.4f 秒\n", elapsed);
    printf("最终计数: %d\n\n", shared_counter);
}

// 最优方式：完全避免共享资源
void optimal_approach(size_t iterations) {
    printf("=== 最优方式（避免共享资源访问）===\n");
    
    struct timeval start, end;
    gettimeofday(&start, NULL);
    
    // 为每个任务预分配结果空间
    int *results = malloc(sizeof(int) * iterations);
    
    // 定义任务块
    void task_block(size_t index) {
        // 模拟一些工作
        usleep(1000); // 1ms
        
        // 每个任务独立处理自己的数据，无需同步
        results[index] = index * 2;
        printf("任务 %zu 完成，结果: %d\n", index, results[index]);
    }
    
    // 使用简化的 dispatch_apply
    simplified_dispatch_apply(iterations, task_block);
    
    // 汇总结果
    int sum = 0;
    for (size_t i = 0; i < iterations; i++) {
        sum += results[i];
    }
    
    free(results);
    
    gettimeofday(&end, NULL);
    long seconds = end.tv_sec - start.tv_sec;
    long microseconds = end.tv_usec - start.tv_usec;
    double elapsed = seconds + microseconds * 1e-6;
    
    printf("最优方式总耗时: %.4f 秒\n", elapsed);
    printf("结果总和: %d\n\n", sum);
}

// 演示数组处理
void array_processing_example() {
    printf("=== 数组并行处理示例 ===\n");
    
    const size_t array_size = 20;
    int *input_array = malloc(sizeof(int) * array_size);
    int *output_array = malloc(sizeof(int) * array_size);
    
    // 初始化输入数组
    for (size_t i = 0; i < array_size; i++) {
        input_array[i] = (int)(i + 1);
    }
    
    printf("输入数组: ");
    for (size_t i = 0; i < array_size; i++) {
        printf("%d ", input_array[i]);
    }
    printf("\n");
    
    // 定义处理任务块
    void process_element(size_t index) {
        // 对每个元素进行平方计算
        output_array[index] = input_array[index] * input_array[index];
        printf("处理元素 %zu: %d -> %d\n", index, input_array[index], output_array[index]);
    }
    
    // 使用 dispatch_apply 并行处理
    simplified_dispatch_apply(array_size, process_element);
    
    printf("输出数组: ");
    for (size_t i = 0; i < array_size; i++) {
        printf("%d ", output_array[i]);
    }
    printf("\n\n");
    
    free(input_array);
    free(output_array);
}

// 演示数值计算
void numerical_computation_example() {
    printf("=== 数值计算示例 ===\n");
    
    const size_t count = 10;
    double *numbers = malloc(sizeof(double) * count);
    double *results = malloc(sizeof(double) * count);
    
    // 初始化数据
    for (size_t i = 0; i < count; i++) {
        numbers[i] = (double)(i + 1) * 0.5;
    }
    
    printf("输入数据: ");
    for (size_t i = 0; i < count; i++) {
        printf("%.2f ", numbers[i]);
    }
    printf("\n");
    
    // 定义计算任务块
    void compute_element(size_t index) {
        double value = numbers[index];
        // 复杂的数学计算：平方根 + 平方
        results[index] = sqrt(value) + value * value;
        printf("计算元素 %zu: %.2f -> %.2f\n", index, value, results[index]);
    }
    
    // 使用 dispatch_apply 并行计算
    simplified_dispatch_apply(count, compute_element);
    
    printf("计算结果: ");
    for (size_t i = 0; i < count; i++) {
        printf("%.2f ", results[i]);
    }
    printf("\n\n");
    
    free(numbers);
    free(results);
}

int main() {
    printf("dispatch_apply 概念演示\n");
    printf("======================\n\n");
    
    const size_t test_iterations = 8; // 使用较小的迭代次数以便观察
    
    // 运行各种示例
    array_processing_example();
    numerical_computation_example();
    
    printf("性能对比测试（迭代次数: %zu）\n", test_iterations);
    printf("==============================\n");
    
    traditional_approach_with_locks(test_iterations);
    dispatch_apply_approach(test_iterations);
    optimal_approach(test_iterations);
    
    printf("关键要点总结:\n");
    printf("============\n");
    printf("1. dispatch_apply 通过批量任务分发减少调度开销\n");
    printf("2. 工作窃取算法避免线程间竞争\n");
    printf("3. 原子操作替代传统锁机制\n");
    printf("4. 预分配结果空间避免共享资源访问\n");
    printf("5. 每个线程处理独立的索引范围，减少同步需求\n");
    
    return 0;
}