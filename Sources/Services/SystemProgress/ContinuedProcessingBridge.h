//
//  ContinuedProcessingBridge.h
//  Tàng Công Các
//
//  Cầu nối `BGContinuedProcessingTask` (iOS 26): thẻ tiến độ do hệ thống vẽ ở màn khoá / Trung tâm thông báo, kèm quyền
//  chạy tiếp khi rời app.
//
//  Vì sao bằng Objective-C: CI build bằng SDK iOS 18.5 nên Swift chưa thấy các lớp này (gọi qua tên lớp lúc chạy), và
//  `BGTaskScheduler` có thể ném `NSException` (Swift không bắt được) khi chạy trong LiveContainer. Mọi hàm ở đây tự bắt
//  ngoại lệ.
//

#ifndef ContinuedProcessingBridge_h
#define ContinuedProcessingBridge_h

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Máy có `BGContinuedProcessingTask` hay không.
BOOL FBContinuedProcessingIsSupported(void);

/// Đăng ký mã tác vụ; mỗi mã chỉ được đăng ký **một lần** trong đời tiến trình. `onStart` / `onExpire` gọi trên main.
/// Trả `nil` khi được, ngược lại là lý do.
NSString *_Nullable FBContinuedProcessingRegister(NSString *identifier,
                                                  void (^onStart)(NSObject *task),
                                                  void (^onExpire)(void));

/// Gửi yêu cầu. Gọi ngoài main. Trả `nil` khi được, ngược lại là lý do; `isPermanent` = gửi lại cũng vô ích.
NSString *_Nullable FBContinuedProcessingSubmit(NSString *identifier,
                                                NSString *title,
                                                NSString *subtitle,
                                                BOOL *isPermanent);

/// Rút yêu cầu còn xếp hàng.
void FBContinuedProcessingCancel(NSString *identifier);

void FBContinuedProcessingSetProgress(NSObject *task, int64_t completed, int64_t total);
void FBContinuedProcessingSetTitle(NSObject *task, NSString *title, NSString *subtitle);
void FBContinuedProcessingComplete(NSObject *task, BOOL success);

NS_ASSUME_NONNULL_END

#endif /* ContinuedProcessingBridge_h */
