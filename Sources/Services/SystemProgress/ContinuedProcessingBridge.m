//
//  ContinuedProcessingBridge.m
//  Tàng Công Các
//
//  Hiện thực `ContinuedProcessingBridge.h` — xem doc ở header.
//

#import "ContinuedProcessingBridge.h"

#import <BackgroundTasks/BackgroundTasks.h>

/// Chữ ký của `BGContinuedProcessingTaskRequest` / `BGContinuedProcessingTask` theo SDK iOS 26.
@protocol FBContinuedProcessingRequest <NSObject>
- (instancetype)initWithIdentifier:(NSString *)identifier title:(NSString *)title subtitle:(NSString *)subtitle;
@end

@protocol FBContinuedProcessingTask <NSObject>
@property (readonly) NSProgress *progress;
- (void)updateTitle:(NSString *)title subtitle:(NSString *)subtitle;
@end

static NSString *FBDescribeException(NSException *exception) {
    return [NSString stringWithFormat:@"%@: %@", exception.name, exception.reason ?: @""];
}

BOOL FBContinuedProcessingIsSupported(void) {
    if (@available(iOS 26.0, *)) {
        Class request = NSClassFromString(@"BGContinuedProcessingTaskRequest");
        Class task = NSClassFromString(@"BGContinuedProcessingTask");
        return [request instancesRespondToSelector:@selector(initWithIdentifier:title:subtitle:)]
            && [task instancesRespondToSelector:@selector(updateTitle:subtitle:)]
            && [task instancesRespondToSelector:@selector(progress)];
    }
    return NO;
}

NSString *FBContinuedProcessingRegister(NSString *identifier,
                                        void (^onStart)(NSObject *task),
                                        void (^onExpire)(void)) {
    @try {
        BOOL registered = [BGTaskScheduler.sharedScheduler
            registerForTaskWithIdentifier:identifier
                               usingQueue:dispatch_get_main_queue()
                            launchHandler:^(__kindof BGTask *task) {
            task.expirationHandler = ^{
                dispatch_async(dispatch_get_main_queue(), onExpire);
            };
            onStart(task);
        }];
        return registered ? nil : @"iOS không nhận mã tác vụ";
    } @catch (NSException *exception) {
        return FBDescribeException(exception);
    }
}

NSString *FBContinuedProcessingSubmit(NSString *identifier, NSString *title, NSString *subtitle, BOOL *isPermanent) {
    *isPermanent = NO;
    @try {
        Class requestClass = NSClassFromString(@"BGContinuedProcessingTaskRequest");
        id request = [(id<FBContinuedProcessingRequest>)[requestClass alloc] initWithIdentifier:identifier
                                                                                        title:title
                                                                                     subtitle:subtitle];
        if (request == nil) {
            *isPermanent = YES;
            return @"không tạo được yêu cầu";
        }
        // `strategy` để mặc định (xếp hàng): quá số thẻ iOS cho phép thì chờ thẻ khác xong.
        NSError *error = nil;
        if ([BGTaskScheduler.sharedScheduler submitTaskRequest:request error:&error]) return nil;
        // Không được phép (thiếu khai báo — LiveContainer) hoặc máy không hỗ trợ.
        *isPermanent = [error.domain isEqualToString:BGTaskSchedulerErrorDomain]
            && (error.code == BGTaskSchedulerErrorCodeNotPermitted || error.code == BGTaskSchedulerErrorCodeUnavailable);
        return [NSString stringWithFormat:@"%@ %ld", error.domain ?: @"?", (long)error.code];
    } @catch (NSException *exception) {
        *isPermanent = YES;
        return FBDescribeException(exception);
    }
}

void FBContinuedProcessingCancel(NSString *identifier) {
    @try {
        [BGTaskScheduler.sharedScheduler cancelTaskRequestWithIdentifier:identifier];
    } @catch (NSException *exception) {
        // Không rút được thì thẻ tự đóng lúc iOS khởi động nó (`SystemProgressCard`).
    }
}

void FBContinuedProcessingSetProgress(NSObject *task, int64_t completed, int64_t total) {
    @try {
        NSProgress *progress = ((id<FBContinuedProcessingTask>)task).progress;
        if (progress.totalUnitCount != total) progress.totalUnitCount = total;
        if (progress.completedUnitCount != completed) progress.completedUnitCount = completed;
    } @catch (NSException *exception) {
        // Thẻ chỉ để xem: lỗi thì bỏ qua, việc vẫn chạy.
    }
}

void FBContinuedProcessingSetTitle(NSObject *task, NSString *title, NSString *subtitle) {
    @try {
        [(id<FBContinuedProcessingTask>)task updateTitle:title subtitle:subtitle];
    } @catch (NSException *exception) {
        // Như trên.
    }
}

void FBContinuedProcessingComplete(NSObject *task, BOOL success) {
    @try {
        [(BGTask *)task setTaskCompletedWithSuccess:success];
    } @catch (NSException *exception) {
        // Như trên.
    }
}
