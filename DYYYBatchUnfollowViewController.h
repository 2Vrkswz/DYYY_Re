#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT BOOL DYYYBatchUnfollowIsActive(void);
FOUNDATION_EXPORT void DYYYBatchUnfollowNotifyResult(id _Nullable user, long long status, NSError *_Nullable error);
FOUNDATION_EXPORT BOOL DYYYIsBatchCleanFollowEnabled(void);

@interface DYYYBatchUnfollowViewController : UIViewController

/// 传入 AWEFollowListUserListViewModel 与宿主 AWEFollowListViewController
+ (void)presentFromViewController:(UIViewController *)hostVC
                userListViewModel:(id)userListViewModel
                     followListVC:(id _Nullable)followListVC;

@end

NS_ASSUME_NONNULL_END
