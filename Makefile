# Makefile for DispatchApplyDemo
# 编译和运行 dispatch_apply 示例

CC = clang
CFLAGS = -Wall -Wextra -std=c99
OBJCFLAGS = -Wall -Wextra
FRAMEWORKS = -framework Foundation
TARGET = DispatchApplyDemo

all: $(TARGET)

$(TARGET): DispatchApplyDemo.m
	$(CC) $(OBJCFLAGS) $(FRAMEWORKS) -o $(TARGET) DispatchApplyDemo.m

run: $(TARGET)
	./$(TARGET)

clean:
	rm -f $(TARGET)

.PHONY: all run clean