#import <UIKit/UIKit.h>

extern NSString *const DYYYAutoPlayStateDidChangeNotification;

@interface FloatingAutoPlayButton : UIButton
@property(nonatomic, assign) CGPoint lastLocation;
@property(nonatomic, assign) BOOL isLocked;
@property(nonatomic, assign) BOOL justToggledLock;
@property(nonatomic, assign) BOOL originalLockState;
@property(nonatomic, strong) NSTimer *fadeTimer;
@property(nonatomic, assign) CGFloat originalAlpha;
@property(nonatomic, strong) UIImageView *iconImageView;
@property(nonatomic, strong) UIView *activeIndicatorDot;
@property(nonatomic, strong) UILabel *statusLabel;
- (void)saveButtonPosition;
- (void)loadSavedPosition;
- (void)refreshIconState;
- (void)resetFadeTimer;
@end

#ifdef __cplusplus
extern "C" {
#endif

extern FloatingAutoPlayButton *autoPlayButton;
extern BOOL isFloatAutoPlayButtonEnabled;
extern BOOL autoPlayButtonForceHidden;

extern CGFloat DYYYResolveAutoPlayButtonSize(CGFloat fallbackSize);
extern void DYYYToggleAutoPlayEnabled(void);
extern void DYYYRefreshAutoPlayButtonState(void);
extern void updateAutoPlayButtonVisibility(void);
extern void DYYYEnsureAutoPlayButtonAttached(void);
extern void DYYYUpdateRightStackAutoPlayButton(UIStackView *rightStack);

#ifdef __cplusplus
}
#endif
