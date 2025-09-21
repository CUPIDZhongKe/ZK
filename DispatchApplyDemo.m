//
//  DispatchApplyDemo.m
//  dispatch_apply 使用示例和性能对比
//
//  Created by AI Assistant
//

#import <Foundation/Foundation.h>
#import <dispatch/dispatch.h>

@interface DispatchApplyDemo : NSObject
@end

@implementation DispatchApplyDemo

#pragma mark - 基础使用示例

// 示例 1：基础并行迭代
- (void)basicExample {
    NSLog(@"=== 基础使用示例 ===");
    
    dispatch_queue_t queue = dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0);
    size_t count = 10;
    
    dispatch_apply(count, queue, ^(size_t index) {
        NSLog(@"Iteration %zu on thread: %@", index, [NSThread currentThread]);
    });
    
    NSLog(@"All tasks completed!");
}

// 示例 2：并行处理数组
- (void)processArrayExample {
    NSLog(@"=== 并行处理数组示例 ===");
    
    NSArray *numbers = @[@1, @2, @3, @4, @5, @6, @7, @8, @9, @10];
    NSMutableArray *squaredNumbers = [NSMutableArray arrayWithCapacity:numbers.count];
    
    // 初始化数组
    for (int i = 0; i < numbers.count; i++) {
        squaredNumbers[i] = @0;
    }
    
    dispatch_apply(numbers.count, dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^(size_t index) {
        NSNumber *number = numbers[index];
        NSNumber *squared = @([number doubleValue] * [number doubleValue]);
        
        // 使用线程安全的方式更新数组
        @synchronized(squaredNumbers) {
            squaredNumbers[index] = squared;
        }
    });
    
    NSLog(@"Original: %@", numbers);
    NSLog(@"Squared:  %@", squaredNumbers);
}

// 示例 3：图像处理模拟
- (void)imageProcessingExample {
    NSLog(@"=== 图像处理示例 ===");
    
    // 模拟图像数据
    NSMutableArray *imageData = [NSMutableArray array];
    for (int i = 0; i < 20; i++) {
        [imageData addObject:@(arc4random_uniform(255))]; // 模拟像素值
    }
    
    NSMutableArray *processedData = [NSMutableArray arrayWithCapacity:imageData.count];
    for (int i = 0; i < imageData.count; i++) {
        processedData[i] = @0;
    }
    
    dispatch_apply(imageData.count, dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^(size_t index) {
        NSNumber *pixelValue = imageData[index];
        
        // 模拟图像处理（应用滤镜效果）
        double processedValue = [pixelValue doubleValue] * 1.2; // 亮度调整
        processedValue = MIN(processedValue, 255.0); // 限制最大值
        
        @synchronized(processedData) {
            processedData[index] = @(processedValue);
        }
    });
    
    NSLog(@"Original pixel values: %@", imageData);
    NSLog(@"Processed pixel values: %@", processedData);
}

#pragma mark - 性能对比示例

// 传统方式：使用 dispatch_group 和锁
- (void)traditionalApproachWithLocks {
    NSLog(@"=== 传统方式（频繁进出临界区）===");
    
    NSMutableArray *results = [NSMutableArray array];
    NSLock *lock = [[NSLock alloc] init];
    dispatch_group_t group = dispatch_group_create();
    
    NSTimeInterval startTime = [NSDate timeIntervalSinceReferenceDate];
    
    for (int i = 0; i < 1000; i++) {
        dispatch_group_async(group, dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
            // 模拟一些计算工作
            NSString *result = [NSString stringWithFormat:@"Result_%d_%d", i, arc4random_uniform(1000)];
            
            [lock lock];        // 进入临界区
            [results addObject:result];
            [lock unlock];      // 退出临界区
        });
    }
    
    dispatch_group_wait(group, DISPATCH_TIME_FOREVER);
    
    NSTimeInterval endTime = [NSDate timeIntervalSinceReferenceDate];
    NSLog(@"传统方式耗时: %.4f 秒", endTime - startTime);
    NSLog(@"处理结果数量: %lu", (unsigned long)results.count);
}

// dispatch_apply 方式：减少临界区访问
- (void)dispatchApplyApproach {
    NSLog(@"=== dispatch_apply 方式（减少临界区访问）===");
    
    NSMutableArray *results = [NSMutableArray array];
    
    NSTimeInterval startTime = [NSDate timeIntervalSinceReferenceDate];
    
    dispatch_apply(1000, dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^(size_t index) {
        // 模拟一些计算工作
        NSString *result = [NSString stringWithFormat:@"Result_%zu_%d", index, arc4random_uniform(1000)];
        
        @synchronized(results) {    // 使用更轻量的同步机制
            [results addObject:result];
        }
    });
    
    NSTimeInterval endTime = [NSDate timeIntervalSinceReferenceDate];
    NSLog(@"dispatch_apply 方式耗时: %.4f 秒", endTime - startTime);
    NSLog(@"处理结果数量: %lu", (unsigned long)results.count);
}

// 最优方式：避免共享资源访问
- (void)optimalApproach {
    NSLog(@"=== 最优方式（避免共享资源访问）===");
    
    NSMutableArray *results = [NSMutableArray arrayWithCapacity:1000];
    
    // 初始化数组
    for (int i = 0; i < 1000; i++) {
        [results addObject:[NSNull null]];
    }
    
    NSTimeInterval startTime = [NSDate timeIntervalSinceReferenceDate];
    
    dispatch_apply(1000, dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^(size_t index) {
        // 模拟一些计算工作
        NSString *result = [NSString stringWithFormat:@"Result_%zu_%d", index, arc4random_uniform(1000)];
        
        // 直接设置指定索引，避免锁操作
        results[index] = result;
    });
    
    NSTimeInterval endTime = [NSDate timeIntervalSinceReferenceDate];
    NSLog(@"最优方式耗时: %.4f 秒", endTime - startTime);
    NSLog(@"处理结果数量: %lu", (unsigned long)results.count);
}

#pragma mark - 实际应用示例

// 示例 4：文件批量处理
- (void)fileProcessingExample {
    NSLog(@"=== 文件处理示例 ===");
    
    // 模拟文件路径数组
    NSMutableArray *filePaths = [NSMutableArray array];
    for (int i = 0; i < 10; i++) {
        [filePaths addObject:[NSString stringWithFormat:@"/path/to/file_%d.txt", i]];
    }
    
    NSMutableArray *processedFiles = [NSMutableArray arrayWithCapacity:filePaths.count];
    for (int i = 0; i < filePaths.count; i++) {
        [processedFiles addObject:[NSNull null]];
    }
    
    dispatch_apply(filePaths.count, dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^(size_t index) {
        NSString *filePath = filePaths[index];
        
        // 模拟文件处理
        NSString *processedContent = [NSString stringWithFormat:@"Processed content for %@", filePath];
        
        // 直接设置结果，避免锁操作
        processedFiles[index] = processedContent;
        
        NSLog(@"Processed file %zu: %@", index, filePath);
    });
    
    NSLog(@"All files processed successfully!");
}

// 示例 5：数值计算
- (void)numericalComputationExample {
    NSLog(@"=== 数值计算示例 ===");
    
    NSArray *numbers = @[@1.5, @2.3, @3.7, @4.1, @5.9, @6.2, @7.8, @8.4, @9.6, @10.0];
    NSMutableArray *results = [NSMutableArray arrayWithCapacity:numbers.count];
    
    // 初始化结果数组
    for (int i = 0; i < numbers.count; i++) {
        [results addObject:@0.0];
    }
    
    dispatch_apply(numbers.count, dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^(size_t index) {
        NSNumber *number = numbers[index];
        double value = [number doubleValue];
        
        // 复杂的数学计算：平方根 + 对数 + 指数
        double result = sqrt(value) + log(value) + exp(value * 0.1);
        
        // 直接设置结果
        results[index] = @(result);
    });
    
    NSLog(@"Original numbers: %@", numbers);
    NSLog(@"Computed results: %@", results);
}

// 示例 6：避免阻塞主线程的最佳实践
- (void)bestPracticeExample {
    NSLog(@"=== 最佳实践示例（避免阻塞主线程）===");
    
    // 在后台队列执行 dispatch_apply
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSLog(@"开始后台处理...");
        
        NSMutableArray *results = [NSMutableArray array];
        
        dispatch_apply(100, dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^(size_t index) {
            // 模拟耗时操作
            usleep(10000); // 10ms
            
            NSString *result = [NSString stringWithFormat:@"Background task %zu", index];
            @synchronized(results) {
                [results addObject:result];
            }
        });
        
        NSLog(@"后台处理完成，结果数量: %lu", (unsigned long)results.count);
        
        // 回到主线程更新UI
        dispatch_async(dispatch_get_main_queue(), ^{
            NSLog(@"回到主线程，可以更新UI了");
        });
    });
    
    NSLog(@"主线程继续执行其他任务...");
}

#pragma mark - 运行所有示例

- (void)runAllExamples {
    NSLog(@"开始运行 dispatch_apply 示例...\n");
    
    [self basicExample];
    NSLog(@"\n");
    
    [self processArrayExample];
    NSLog(@"\n");
    
    [self imageProcessingExample];
    NSLog(@"\n");
    
    [self traditionalApproachWithLocks];
    NSLog(@"\n");
    
    [self dispatchApplyApproach];
    NSLog(@"\n");
    
    [self optimalApproach];
    NSLog(@"\n");
    
    [self fileProcessingExample];
    NSLog(@"\n");
    
    [self numericalComputationExample];
    NSLog(@"\n");
    
    [self bestPracticeExample];
    
    // 等待后台任务完成
    sleep(2);
    
    NSLog(@"\n所有示例运行完成！");
}

@end

#pragma mark - 主函数

int main(int argc, const char * argv[]) {
    @autoreleasepool {
        DispatchApplyDemo *demo = [[DispatchApplyDemo alloc] init];
        [demo runAllExamples];
    }
    return 0;
}