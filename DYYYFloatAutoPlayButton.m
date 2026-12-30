#import "DYYYFloatAutoPlayButton.h"
#import "DYYYAutoPlayDefaultIcons.h"
#import "DYYYFloatClearButton.h"
#import "DYYYFloatSpeedButton.h"
#import "DYYYToast.h"
#import "DYYYUtils.h"
#import <objc/message.h>
#import <objc/runtime.h>

NSString *const DYYYAutoPlayStateDidChangeNotification = @"DYYYAutoPlayStateDidChangeNotification";

FloatingAutoPlayButton *autoPlayButton = nil;
BOOL isFloatAutoPlayButtonEnabled = NO;
BOOL autoPlayButtonForceHidden = NO;

static const NSInteger kDYYYRightStackAutoPlayTag = 232391;
static char kDYYYOriginalShareCustomSpacingKey;

static UIImage *DYYYDefaultAutoPlayOffImage(void) {
    static UIImage *img = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
      NSData *data = [NSData dataWithBytesNoCopy:(void *)kDYYYAutoPlayOffIconPNG length:kDYYYAutoPlayOffIconPNG_len freeWhenDone:NO];
      img = [UIImage imageWithData:data scale:3.0];
    });
    return img;
}

static UIImage *DYYYDefaultAutoPlayOnImage(void) {
    static UIImage *img = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
      NSData *data = [NSData dataWithBytesNoCopy:(void *)kDYYYAutoPlayOnIconPNG length:kDYYYAutoPlayOnIconPNG_len freeWhenDone:NO];
      img = [UIImage imageWithData:data scale:3.0];
    });
    return img;
}

static NSData *DYYYLoadCustomAutoPlayIconData(NSString *fileName) {
    NSString *documentsPath = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    if (documentsPath.length == 0 || fileName.length == 0) {
        return nil;
    }
    NSString *iconPath = [documentsPath stringByAppendingPathComponent:[NSString stringWithFormat:@"DYYY/%@", fileName]];
    return [NSData dataWithContentsOfFile:iconPath];
}

static void DYYYApplyImageDataToImageView(UIImageView *imageView, NSData *imgData, UIImage *fallbackImage) {
    if (!imageView) {
        return;
    }
    if (imgData.length > 0) {
        NSArray<UIImage *> *frames = nil;
        CGFloat totalDuration = 0.0;
        BOOL hasFrames = [DYYYUtils framesFromAnimatedData:imgData
                                                     scale:[UIScreen mainScreen].scale
                                                    images:&frames
                                             totalDuration:&totalDuration];
        if (hasFrames && frames.count > 1) {
            imageView.image = nil;
            imageView.animationImages = frames;
            imageView.animationDuration = totalDuration > 0 ? totalDuration : 1.0;
            imageView.animationRepeatCount = 0;
            [imageView startAnimating];
            return;
        }
        [imageView stopAnimating];
        imageView.animationImages = nil;
        UIImage *staticImg = (hasFrames && frames.count > 0) ? frames.firstObject : [UIImage imageWithData:imgData];
        imageView.image = staticImg ?: fallbackImage;
        return;
    }
    [imageView stopAnimating];
    imageView.animationImages = nil;
    imageView.image = fallbackImage;
}

static void DYYYApplyAutoPlayAppearance(UIImageView *imageView, UIView *activeDot, BOOL isOn) {
    if (!imageView) {
        return;
    }
    NSData *customOffData = DYYYLoadCustomAutoPlayIconData(@"zidonglianbo.gif");
    NSData *customOnData = DYYYLoadCustomAutoPlayIconData(@"zidonglianbo_on.gif");

    if (isOn) {
        if (customOnData.length > 0) {
            DYYYApplyImageDataToImageView(imageView, customOnData, DYYYDefaultAutoPlayOnImage());
            imageView.alpha = 1.0;
            activeDot.hidden = YES;
        } else if (customOffData.length > 0) {
            // 用户仅设置了单张自定义图标：开启态保持 100% 亮度并显示青绿色状态圆点
            DYYYApplyImageDataToImageView(imageView, customOffData, DYYYDefaultAutoPlayOnImage());
            imageView.alpha = 1.0;
            activeDot.hidden = NO;
        } else {
            DYYYApplyImageDataToImageView(imageView, nil, DYYYDefaultAutoPlayOnImage());
            imageView.alpha = 1.0;
            activeDot.hidden = YES;
        }
    } else {
        if (customOffData.length > 0) {
            DYYYApplyImageDataToImageView(imageView, customOffData, DYYYDefaultAutoPlayOffImage());
            imageView.alpha = (customOnData.length > 0) ? 1.0 : 0.72;
            activeDot.hidden = YES;
        } else {
            DYYYApplyImageDataToImageView(imageView, nil, DYYYDefaultAutoPlayOffImage());
            imageView.alpha = 1.0;
            activeDot.hidden = YES;
        }
    }
}

CGFloat DYYYResolveAutoPlayButtonSize(CGFloat fallbackSize) {
    CGFloat savedSize = [[NSUserDefaults standardUserDefaults] floatForKey:@"DYYYAutoPlayButtonSize"];
    if (savedSize >= 20.0 && savedSize <= 60.0) {
        return savedSize;
    }
    return fallbackSize > 0.0 ? fallbackSize : 38.0;
}

void DYYYToggleAutoPlayEnabled(void) {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    BOOL newState = ![defaults boolForKey:@"DYYYEnableAutoPlay"];
    [defaults setBool:newState forKey:@"DYYYEnableAutoPlay"];
    [defaults synchronize];

    // 实时同步抖音原生 AWEFeedIPhoneAutoPlayManager，无需重启立即生效
    Class managerClass = NSClassFromString(@"AWEFeedIPhoneAutoPlayManager");
    if (managerClass && [managerClass respondsToSelector:@selector(sharedInstance)]) {
        id manager = [managerClass performSelector:@selector(sharedInstance)];
        if (manager) {
            if ([manager respondsToSelector:@selector(setFeedIphoneAutoPlayState:)]) {
                ((void (*)(id, SEL, BOOL))objc_msgSend)(manager, @selector(setFeedIphoneAutoPlayState:), newState);
            }
            if ([manager respondsToSelector:@selector(setAutoPlayOpen:)]) {
                ((void (*)(id, SEL, BOOL))objc_msgSend)(manager, @selector(setAutoPlayOpen:), newState);
            }
            if ([manager respondsToSelector:@selector(saveAutoPlayState)]) {
                ((void (*)(id, SEL))objc_msgSend)(manager, @selector(saveAutoPlayState));
            }
        }
    }

    if (@available(iOS 10.0, *)) {
        UIImpactFeedbackGenerator *generator = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
        [generator prepare];
        [generator impactOccurred];
    }

    [DYYYToast showSuccessToastWithMessage:newState ? @"已开启自动连播" : @"已关闭自动连播"];
    [[NSNotificationCenter defaultCenter] postNotificationName:DYYYAutoPlayStateDidChangeNotification object:nil];
}

static BOOL DYYYShouldHideFloatingAutoPlayButton(void) {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    if (![defaults boolForKey:@"DYYYEnableFloatAutoPlayButton"]) {
        return YES;
    }
    // 若开启了「嵌入右侧操作栏」，则隐藏自由悬浮按钮，避免同时出现两个按钮
    if ([defaults boolForKey:@"DYYYAutoPlayButtonInRightStack"]) {
        return YES;
    }
    if (!dyyyInteractionViewVisible) {
        return YES;
    }
    BOOL clearModeActive = (hideButton && hideButton.isElementsHidden);
    if (clearModeActive) {
        if ([defaults boolForKey:@"DYYYHideAutoPlay"]) {
            return YES;
        }
        return autoPlayButtonForceHidden;
    }
    if (dyyyCommentViewVisible) {
        return YES;
    }
    if (autoPlayButtonForceHidden) {
        return YES;
    }
    return NO;
}

void updateAutoPlayButtonVisibility(void) {
    if (!autoPlayButton) {
        return;
    }
    BOOL hidden = DYYYShouldHideFloatingAutoPlayButton();
    void (^applyBlock)(void) = ^{
      if (autoPlayButton && autoPlayButton.hidden != hidden) {
          autoPlayButton.hidden = hidden;
      }
    };
    if ([NSThread isMainThread]) {
        applyBlock();
    } else {
        dispatch_async(dispatch_get_main_queue(), applyBlock);
    }
}

void DYYYRefreshAutoPlayButtonState(void) {
    [[NSNotificationCenter defaultCenter] postNotificationName:DYYYAutoPlayStateDidChangeNotification object:nil];
    DYYYEnsureAutoPlayButtonAttached();
}

void DYYYEnsureAutoPlayButtonAttached(void) {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    isFloatAutoPlayButtonEnabled = [defaults boolForKey:@"DYYYEnableFloatAutoPlayButton"];
    BOOL inRightStack = [defaults boolForKey:@"DYYYAutoPlayButtonInRightStack"];

    if (!isFloatAutoPlayButtonEnabled || inRightStack) {
        if (autoPlayButton) {
            autoPlayButton.hidden = YES;
        }
        return;
    }

    CGFloat btnSize = DYYYResolveAutoPlayButtonSize(38.0);
    if (!autoPlayButton) {
        CGRect screenBounds = [UIScreen mainScreen].bounds;
        CGRect initialFrame = CGRectMake(screenBounds.size.width - btnSize - 12.0,
                                         screenBounds.size.height * 0.50 - btnSize / 2.0,
                                         btnSize,
                                         btnSize);
        autoPlayButton = [[FloatingAutoPlayButton alloc] initWithFrame:initialFrame];
    } else {
        if (fabs(autoPlayButton.frame.size.width - btnSize) > 0.5) {
            CGPoint center = autoPlayButton.center;
            autoPlayButton.frame = CGRectMake(0, 0, btnSize, btnSize);
            autoPlayButton.center = center;
        }
        [autoPlayButton refreshIconState];
    }

    UIWindow *activeWin = [DYYYUtils getActiveWindow];
    if (activeWin && autoPlayButton.superview != activeWin) {
        [activeWin addSubview:autoPlayButton];
        [autoPlayButton loadSavedPosition];
    }
    if (activeWin) {
        [activeWin bringSubviewToFront:autoPlayButton];
    }
    updateAutoPlayButtonVisibility();
}

#pragma mark - FloatingAutoPlayButton

@implementation FloatingAutoPlayButton

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.accessibilityLabel = @"DYYYAutoPlaySwitchButton";
        self.backgroundColor = [UIColor clearColor];
        self.clipsToBounds = NO;
        self.userInteractionEnabled = YES;
        self.originalAlpha = 0.96;
        self.alpha = 0.92;

        // 图标视图（默认尺寸与右侧点赞/收藏一致，带轻微阴影确保亮色视频背景清晰）
        UIImageView *iv = [[UIImageView alloc] initWithFrame:self.bounds];
        iv.contentMode = UIViewContentModeScaleAspectFit;
        iv.userInteractionEnabled = NO;
        iv.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        iv.layer.shadowColor = [UIColor blackColor].CGColor;
        iv.layer.shadowOffset = CGSizeMake(0, 1.0);
        iv.layer.shadowOpacity = 0.45;
        iv.layer.shadowRadius = 2.0;
        [self addSubview:iv];
        self.iconImageView = iv;

        // 开启态小圆点（仅在用户只设置了单张自定义图标时显示）
        UIView *dot = [[UIView alloc] initWithFrame:CGRectMake(frame.size.width - 9.0, frame.size.height - 9.0, 8.0, 8.0)];
        dot.backgroundColor = [UIColor colorWithRed:0.102 green:0.820 blue:0.722 alpha:1.0];
        dot.layer.cornerRadius = 4.0;
        dot.layer.borderWidth = 1.2;
        dot.layer.borderColor = [UIColor whiteColor].CGColor;
        dot.userInteractionEnabled = NO;
        dot.hidden = YES;
        dot.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleTopMargin;
        [self addSubview:dot];
        self.activeIndicatorDot = dot;

        // 底部状态文字（开启 / 关闭）
        UILabel *label = [[UILabel alloc] initWithFrame:CGRectMake(-12.0, frame.size.height + 2.0, frame.size.width + 24.0, 16.0)];
        label.textAlignment = NSTextAlignmentCenter;
        label.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightMedium];
        label.textColor = [UIColor colorWithWhite:1.0 alpha:0.95];
        label.userInteractionEnabled = NO;
        label.layer.shadowColor = [UIColor blackColor].CGColor;
        label.layer.shadowOffset = CGSizeMake(0, 1.0);
        label.layer.shadowOpacity = 0.55;
        label.layer.shadowRadius = 1.5;
        [self addSubview:label];
        self.statusLabel = label;

        self.isLocked = [[NSUserDefaults standardUserDefaults] boolForKey:@"DYYYAutoPlayButtonLocked"];
        self.justToggledLock = NO;

        [self refreshIconState];
        [self setupGestures];
        [self loadSavedPosition];
        [self resetFadeTimer];

        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(refreshIconState)
                                                     name:DYYYAutoPlayStateDidChangeNotification
                                                   object:nil];
    }
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [self.fadeTimer invalidate];
    self.fadeTimer = nil;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    self.iconImageView.frame = self.bounds;
    CGFloat dotSize = MAX(7.0, MIN(10.0, self.bounds.size.width * 0.22));
    self.activeIndicatorDot.frame = CGRectMake(self.bounds.size.width - dotSize - 1.0,
                                               self.bounds.size.height - dotSize - 1.0,
                                               dotSize,
                                               dotSize);
    self.activeIndicatorDot.layer.cornerRadius = dotSize / 2.0;
    self.statusLabel.frame = CGRectMake(-12.0, self.bounds.size.height + 2.0, self.bounds.size.width + 24.0, 16.0);
}

- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event {
    CGRect expanded = CGRectMake(-6.0, -4.0, self.bounds.size.width + 12.0, self.bounds.size.height + 22.0);
    return CGRectContainsPoint(expanded, point);
}

- (void)setupGestures {
    [self addTarget:self action:@selector(handleTap) forControlEvents:UIControlEventTouchUpInside];

    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePan:)];
    [self addGestureRecognizer:pan];

    UILongPressGestureRecognizer *longPress = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(handleLongPress:)];
    longPress.minimumPressDuration = 0.5;
    [self addGestureRecognizer:longPress];
}

- (void)refreshIconState {
    BOOL isOn = [[NSUserDefaults standardUserDefaults] boolForKey:@"DYYYEnableAutoPlay"];
    dispatch_block_t block = ^{
      DYYYApplyAutoPlayAppearance(self.iconImageView, self.activeIndicatorDot, isOn);
      self.statusLabel.text = isOn ? @"开启" : @"关闭";
    };
    if ([NSThread isMainThread]) {
        block();
    } else {
        dispatch_async(dispatch_get_main_queue(), block);
    }
}

- (void)handleTap {
    if (self.justToggledLock) {
        self.justToggledLock = NO;
        return;
    }
    [self resetFadeTimer];

    [UIView animateWithDuration:0.08
        animations:^{
          self.transform = CGAffineTransformMakeScale(0.88, 0.88);
        }
        completion:^(BOOL finished) {
          [UIView animateWithDuration:0.15
                           animations:^{
                             self.transform = CGAffineTransformIdentity;
                           }];
        }];

    DYYYToggleAutoPlayEnabled();
}

- (void)handlePan:(UIPanGestureRecognizer *)gesture {
    if (self.isLocked) {
        return;
    }
    UIView *superview = self.superview;
    if (!superview) {
        return;
    }
    if (gesture.state == UIGestureRecognizerStateBegan) {
        self.lastLocation = self.center;
        [self resetFadeTimer];
    } else if (gesture.state == UIGestureRecognizerStateChanged) {
        CGPoint translation = [gesture translationInView:superview];
        CGFloat halfW = self.bounds.size.width * 0.5;
        CGFloat halfH = self.bounds.size.height * 0.5;
        CGFloat newX = MIN(MAX(self.lastLocation.x + translation.x, halfW + 4.0), superview.bounds.size.width - halfW - 4.0);
        CGFloat newY = MIN(MAX(self.lastLocation.y + translation.y, halfH + 44.0), superview.bounds.size.height - halfH - 44.0);
        self.center = CGPointMake(newX, newY);
    } else if (gesture.state == UIGestureRecognizerStateEnded || gesture.state == UIGestureRecognizerStateCancelled) {
        [self saveButtonPosition];
        [self resetFadeTimer];
    }
}

- (void)handleLongPress:(UILongPressGestureRecognizer *)gesture {
    if (gesture.state == UIGestureRecognizerStateBegan) {
        self.isLocked = !self.isLocked;
        self.justToggledLock = YES;
        [[NSUserDefaults standardUserDefaults] setBool:self.isLocked forKey:@"DYYYAutoPlayButtonLocked"];
        [[NSUserDefaults standardUserDefaults] synchronize];
        [DYYYToast showSuccessToastWithMessage:self.isLocked ? @"连播按钮位置已锁定" : @"连播按钮位置已解锁"];
        [self resetFadeTimer];
    }
}

- (void)saveButtonPosition {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults setFloat:self.center.x forKey:@"DYYYAutoPlayButtonPositionX"];
    [defaults setFloat:self.center.y forKey:@"DYYYAutoPlayButtonPositionY"];
    [defaults synchronize];
}

- (void)loadSavedPosition {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    if ([defaults objectForKey:@"DYYYAutoPlayButtonPositionX"] && [defaults objectForKey:@"DYYYAutoPlayButtonPositionY"]) {
        CGFloat x = [defaults floatForKey:@"DYYYAutoPlayButtonPositionX"];
        CGFloat y = [defaults floatForKey:@"DYYYAutoPlayButtonPositionY"];
        CGRect bounds = self.superview ? self.superview.bounds : [UIScreen mainScreen].bounds;
        if (bounds.size.width > 0 && bounds.size.height > 0) {
            CGFloat halfW = self.bounds.size.width * 0.5;
            CGFloat halfH = self.bounds.size.height * 0.5;
            x = MIN(MAX(x, halfW + 4.0), bounds.size.width - halfW - 4.0);
            y = MIN(MAX(y, halfH + 44.0), bounds.size.height - halfH - 44.0);
            self.center = CGPointMake(x, y);
        }
    }
}

- (void)resetFadeTimer {
    [self.fadeTimer invalidate];
    self.fadeTimer = nil;
    self.alpha = self.originalAlpha;

    __weak typeof(self) weakSelf = self;
    self.fadeTimer = [NSTimer scheduledTimerWithTimeInterval:3.0
                                                     repeats:NO
                                                       block:^(NSTimer *timer) {
                                                         __strong typeof(weakSelf) strongSelf = weakSelf;
                                                         if (!strongSelf) return;
                                                         [UIView animateWithDuration:0.35
                                                                          animations:^{
                                                                            strongSelf.alpha = 0.72;
                                                                          }];
                                                       }];
}

@end

#pragma mark - Embedded Right-Column AutoPlay Control (Same Column & Spacing as Like/Collect/Share)

@interface DYYYRightStackAutoPlayView : UIView
@property(nonatomic, strong) UIButton *actionButton;
@property(nonatomic, strong) UIImageView *iconImageView;
@property(nonatomic, strong) UIView *activeIndicatorDot;
@property(nonatomic, strong) UILabel *statusLabel;
@property(nonatomic, strong) NSLayoutConstraint *widthConstraint;
@property(nonatomic, strong) NSLayoutConstraint *heightConstraint;
@property(nonatomic, strong) NSLayoutConstraint *iconCenterXConstraint;
@property(nonatomic, strong) NSLayoutConstraint *iconTopConstraint;
@property(nonatomic, strong) NSLayoutConstraint *iconWidthConstraint;
@property(nonatomic, strong) NSLayoutConstraint *iconHeightConstraint;
@property(nonatomic, strong) NSLayoutConstraint *labelTopConstraint;
- (void)updateContainerWidth:(CGFloat)containerWidth
             containerHeight:(CGFloat)containerHeight
                 iconCenterX:(CGFloat)iconCenterX
                     iconTop:(CGFloat)iconTop
                    iconSize:(CGFloat)iconSize
                    labelGap:(CGFloat)labelGap
                   labelFont:(UIFont *)labelFont;
- (void)refreshIconState;
@end

@implementation DYYYRightStackAutoPlayView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.tag = kDYYYRightStackAutoPlayTag;
        self.backgroundColor = [UIColor clearColor];
        self.translatesAutoresizingMaskIntoConstraints = NO;
        self.userInteractionEnabled = YES;

        UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
        btn.translatesAutoresizingMaskIntoConstraints = NO;
        btn.backgroundColor = [UIColor clearColor];
        btn.accessibilityLabel = @"自动连播";
        [btn addTarget:self action:@selector(handleTap) forControlEvents:UIControlEventTouchUpInside];
        [self addSubview:btn];
        self.actionButton = btn;

        UIImageView *iv = [[UIImageView alloc] init];
        iv.translatesAutoresizingMaskIntoConstraints = NO;
        iv.contentMode = UIViewContentModeScaleAspectFit;
        iv.userInteractionEnabled = NO;
        iv.layer.shadowColor = [UIColor blackColor].CGColor;
        iv.layer.shadowOffset = CGSizeMake(0, 1.0);
        iv.layer.shadowOpacity = 0.4;
        iv.layer.shadowRadius = 1.8;
        [btn addSubview:iv];
        self.iconImageView = iv;

        UIView *dot = [[UIView alloc] init];
        dot.translatesAutoresizingMaskIntoConstraints = NO;
        dot.backgroundColor = [UIColor colorWithRed:0.102 green:0.820 blue:0.722 alpha:1.0];
        dot.layer.cornerRadius = 4.0;
        dot.layer.borderWidth = 1.2;
        dot.layer.borderColor = [UIColor whiteColor].CGColor;
        dot.userInteractionEnabled = NO;
        dot.hidden = YES;
        [btn addSubview:dot];
        self.activeIndicatorDot = dot;

        UILabel *label = [[UILabel alloc] init];
        label.translatesAutoresizingMaskIntoConstraints = NO;
        label.textAlignment = NSTextAlignmentCenter;
        label.font = [UIFont systemFontOfSize:12.5 weight:UIFontWeightMedium];
        label.textColor = [UIColor colorWithWhite:1.0 alpha:0.95];
        label.userInteractionEnabled = NO;
        label.layer.shadowColor = [UIColor blackColor].CGColor;
        label.layer.shadowOffset = CGSizeMake(0, 1.0);
        label.layer.shadowOpacity = 0.55;
        label.layer.shadowRadius = 1.5;
        [btn addSubview:label];
        self.statusLabel = label;

        self.widthConstraint = [self.widthAnchor constraintEqualToConstant:56.0];
        self.heightConstraint = [self.heightAnchor constraintEqualToConstant:58.0];
        self.iconCenterXConstraint = [iv.centerXAnchor constraintEqualToAnchor:btn.leadingAnchor constant:28.0];
        self.iconTopConstraint = [iv.topAnchor constraintEqualToAnchor:btn.topAnchor constant:2.0];
        self.iconWidthConstraint = [iv.widthAnchor constraintEqualToConstant:38.0];
        self.iconHeightConstraint = [iv.heightAnchor constraintEqualToConstant:38.0];
        self.labelTopConstraint = [label.topAnchor constraintEqualToAnchor:iv.bottomAnchor constant:2.0];

        [NSLayoutConstraint activateConstraints:@[
            self.widthConstraint,
            self.heightConstraint,
            [btn.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
            [btn.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
            [btn.topAnchor constraintEqualToAnchor:self.topAnchor],
            [btn.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
            self.iconCenterXConstraint,
            self.iconTopConstraint,
            self.iconWidthConstraint,
            self.iconHeightConstraint,
            [label.centerXAnchor constraintEqualToAnchor:iv.centerXAnchor],
            self.labelTopConstraint,
            [dot.widthAnchor constraintEqualToConstant:8.0],
            [dot.heightAnchor constraintEqualToConstant:8.0],
            [dot.trailingAnchor constraintEqualToAnchor:iv.trailingAnchor constant:-1.0],
            [dot.bottomAnchor constraintEqualToAnchor:iv.bottomAnchor constant:-1.0],
        ]];

        [self refreshIconState];

        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(refreshIconState)
                                                     name:DYYYAutoPlayStateDidChangeNotification
                                                   object:nil];
    }
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)updateContainerWidth:(CGFloat)containerWidth
             containerHeight:(CGFloat)containerHeight
                 iconCenterX:(CGFloat)iconCenterX
                     iconTop:(CGFloat)iconTop
                    iconSize:(CGFloat)iconSize
                    labelGap:(CGFloat)labelGap
                   labelFont:(UIFont *)labelFont {
    CGFloat finalWidth = MAX(containerWidth, iconSize + 8.0);
    CGFloat minHeight = iconTop + iconSize + labelGap + 16.0;
    CGFloat finalHeight = MAX(containerHeight, minHeight);
    CGFloat halfIcon = iconSize * 0.5;
    CGFloat finalCenterX = (iconCenterX > 0.0) ? MIN(MAX(iconCenterX, halfIcon), finalWidth - halfIcon) : (finalWidth * 0.5);

    if (fabs(self.widthConstraint.constant - finalWidth) > 0.5) {
        self.widthConstraint.constant = finalWidth;
    }
    if (fabs(self.heightConstraint.constant - finalHeight) > 0.5) {
        self.heightConstraint.constant = finalHeight;
    }
    if (fabs(self.iconCenterXConstraint.constant - finalCenterX) > 0.5) {
        self.iconCenterXConstraint.constant = finalCenterX;
    }
    if (fabs(self.iconTopConstraint.constant - iconTop) > 0.5) {
        self.iconTopConstraint.constant = iconTop;
    }
    if (fabs(self.iconWidthConstraint.constant - iconSize) > 0.5) {
        self.iconWidthConstraint.constant = iconSize;
        self.iconHeightConstraint.constant = iconSize;
    }
    if (fabs(self.labelTopConstraint.constant - labelGap) > 0.5) {
        self.labelTopConstraint.constant = labelGap;
    }
    if (labelFont && ![self.statusLabel.font isEqual:labelFont]) {
        self.statusLabel.font = labelFont;
    }
}

- (void)refreshIconState {
    BOOL isOn = [[NSUserDefaults standardUserDefaults] boolForKey:@"DYYYEnableAutoPlay"];
    dispatch_block_t block = ^{
      DYYYApplyAutoPlayAppearance(self.iconImageView, self.activeIndicatorDot, isOn);
      self.statusLabel.text = isOn ? @"开启" : @"关闭";
    };
    if ([NSThread isMainThread]) {
        block();
    } else {
        dispatch_async(dispatch_get_main_queue(), block);
    }
}

- (void)handleTap {
    [UIView animateWithDuration:0.08
        animations:^{
          self.iconImageView.transform = CGAffineTransformMakeScale(0.86, 0.86);
        }
        completion:^(BOOL finished) {
          [UIView animateWithDuration:0.15
                           animations:^{
                             self.iconImageView.transform = CGAffineTransformIdentity;
                           }];
        }];
    DYYYToggleAutoPlayEnabled();
}

@end

static UIButton *DYYYFindFeedVideoButtonInView(UIView *root) {
    Class feedBtnClass = NSClassFromString(@"AWEFeedVideoButton");
    if (!feedBtnClass || !root) {
        return nil;
    }
    if ([root isKindOfClass:feedBtnClass]) {
        return (UIButton *)root;
    }
    for (UIView *sub in root.subviews) {
        UIButton *found = DYYYFindFeedVideoButtonInView(sub);
        if (found) {
            return found;
        }
    }
    return nil;
}

static UILabel *DYYYFindActionCountLabelInView(UIView *root, UIView *iconView) {
    if (!root) {
        return nil;
    }
    if ([root isKindOfClass:[UILabel class]] && !root.hidden && root.alpha > 0.01) {
        UILabel *lbl = (UILabel *)root;
        if (lbl.text.length > 0 && lbl.bounds.size.height > 6.0 && lbl.bounds.size.height < 28.0) {
            return lbl;
        }
    }
    for (UIView *sub in root.subviews) {
        if (sub == iconView) continue;
        UILabel *found = DYYYFindActionCountLabelInView(sub, iconView);
        if (found) {
            return found;
        }
    }
    return nil;
}

static BOOL DYYYContainsMusicCoverInView(UIView *root) {
    Class musicClass = NSClassFromString(@"AWEMusicCoverButton");
    Class listenClass = NSClassFromString(@"AWEPlayInteractionListenFeedView");
    if (!root) {
        return NO;
    }
    if ((musicClass && [root isKindOfClass:musicClass]) || (listenClass && [root isKindOfClass:listenClass])) {
        return YES;
    }
    for (UIView *sub in root.subviews) {
        if (DYYYContainsMusicCoverInView(sub)) {
            return YES;
        }
    }
    return NO;
}

static UIView *DYYYFindVisibleIconViewInButton(UIButton *btn) {
    if (!btn) {
        return nil;
    }
    if (btn.imageView && !btn.imageView.hidden && btn.imageView.alpha > 0.01 && btn.imageView.bounds.size.width >= 20.0 && btn.imageView.bounds.size.width <= 56.0) {
        return btn.imageView;
    }
    // 兜底查找自定义 UIImageView 或 Lottie 动画视图
    for (UIView *sub in btn.subviews) {
        if (sub.hidden || sub.alpha <= 0.01) continue;
        CGFloat w = sub.bounds.size.width;
        CGFloat h = sub.bounds.size.height;
        if (w >= 20.0 && w <= 56.0 && h >= 20.0 && h <= 56.0 && ([sub isKindOfClass:[UIImageView class]] || [NSStringFromClass([sub class]) containsString:@"LOT"])) {
            return sub;
        }
    }
    return nil;
}

void DYYYUpdateRightStackAutoPlayButton(UIStackView *rightStack) {
    if (![rightStack isKindOfClass:[UIStackView class]]) {
        return;
    }

    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    BOOL shouldEmbed = [defaults boolForKey:@"DYYYEnableFloatAutoPlayButton"] && [defaults boolForKey:@"DYYYAutoPlayButtonInRightStack"];

    DYYYRightStackAutoPlayView *existing = nil;
    for (UIView *sub in rightStack.arrangedSubviews) {
        if (sub.tag == kDYYYRightStackAutoPlayTag && [sub isKindOfClass:[DYYYRightStackAutoPlayView class]]) {
            existing = (DYYYRightStackAutoPlayView *)sub;
            break;
        }
    }

    if (!shouldEmbed) {
        if (existing) {
            [rightStack removeArrangedSubview:existing];
            [existing removeFromSuperview];
        }
        return;
    }

    // 仅在包含点赞/评论/收藏/分享等核心按钮的右侧垂直栈中插入
    if (rightStack.axis != UILayoutConstraintAxisVertical) {
        return;
    }

    NSArray<UIView *> *arranged = rightStack.arrangedSubviews;
    NSMutableArray<UIView *> *actionContainers = [NSMutableArray array];
    NSInteger lastActionIndex = -1;
    NSInteger musicIndex = -1;

    for (NSInteger i = 0; i < (NSInteger)arranged.count; i++) {
        UIView *itemView = arranged[i];
        if (itemView == existing) {
            continue;
        }
        UIButton *feedBtn = DYYYFindFeedVideoButtonInView(itemView);
        if (feedBtn) {
            if (!itemView.hidden && itemView.bounds.size.height > 10.0) {
                [actionContainers addObject:itemView];
            }
            lastActionIndex = i;
        } else if (musicIndex < 0 && DYYYContainsMusicCoverInView(itemView)) {
            musicIndex = i;
        }
    }

    if (actionContainers.count == 0) {
        return;
    }

    // 1. 直接在 rightStack 坐标系中精确测量相邻可见操作按钮（分享/收藏）的图标中心 X、尺寸、顶部 Y 与文字样式
    UIView *anchorView = actionContainers.lastObject;
    UIButton *anchorBtn = DYYYFindFeedVideoButtonInView(anchorView);
    CGFloat stackWidth = rightStack.bounds.size.width;
    CGFloat measuredContainerWidth = (stackWidth >= 36.0) ? stackWidth : anchorView.bounds.size.width;
    CGFloat measuredContainerHeight = anchorView.bounds.size.height;
    CGFloat measuredIconSize = 38.0;
    CGFloat measuredIconTop = 2.0;
    CGFloat measuredLabelGap = 2.0;
    UIFont *measuredLabelFont = nil;

    // 优先取真实图标视图在 rightStack 中的中心 X；若取不到则取 AWEFeedVideoButton 本身在 rightStack 中的中心 X
    CGFloat targetMidXInStack = (anchorView.frame.size.width > 0.0) ? CGRectGetMidX(anchorView.frame) : (measuredContainerWidth * 0.5);
    if (anchorBtn) {
        UIView *iconSub = DYYYFindVisibleIconViewInButton(anchorBtn);
        if (iconSub) {
            CGRect iconInStack = [iconSub convertRect:iconSub.bounds toView:rightStack];
            CGRect iconInAnchor = [iconSub convertRect:iconSub.bounds toView:anchorView];
            CGFloat candSize = MAX(iconInAnchor.size.width, iconInAnchor.size.height);
            if (candSize >= 24.0 && candSize <= 48.0) {
                measuredIconSize = candSize;
            }
            if (CGRectGetMidX(iconInStack) > 4.0) {
                targetMidXInStack = CGRectGetMidX(iconInStack);
            }
            if (CGRectGetMinY(iconInAnchor) >= 0.0 && CGRectGetMinY(iconInAnchor) < 24.0) {
                measuredIconTop = CGRectGetMinY(iconInAnchor);
            }

            UILabel *countLabel = DYYYFindActionCountLabelInView(anchorView, iconSub);
            if (countLabel) {
                measuredLabelFont = countLabel.font;
                CGRect labelInAnchor = [countLabel convertRect:countLabel.bounds toView:anchorView];
                CGFloat gap = CGRectGetMinY(labelInAnchor) - CGRectGetMaxY(iconInAnchor);
                if (gap >= -2.0 && gap <= 12.0) {
                    measuredLabelGap = MAX(0.0, gap);
                }
            }
        } else if (anchorBtn.bounds.size.width > 0.0) {
            CGRect btnInStack = [anchorBtn convertRect:anchorBtn.bounds toView:rightStack];
            if (CGRectGetMidX(btnInStack) > 4.0) {
                targetMidXInStack = CGRectGetMidX(btnInStack);
            }
            UILabel *countLabel = DYYYFindActionCountLabelInView(anchorView, nil);
            if (countLabel) {
                measuredLabelFont = countLabel.font;
            }
        }
    }

    // 图标大小：未手动设置时与右侧点赞/收藏/分享图标完全一致；若手动缩放则保持同一中心点对齐
    CGFloat finalIconSize = DYYYResolveAutoPlayButtonSize(measuredIconSize);
    CGFloat adjustedIconTop = MAX(0.0, measuredIconTop + (measuredIconSize - finalIconSize) * 0.5);
    CGFloat finalContainerWidth = (measuredContainerWidth >= 36.0) ? measuredContainerWidth : MAX(52.0, finalIconSize + 8.0);
    CGFloat finalContainerHeight = (measuredContainerHeight >= 36.0) ? measuredContainerHeight : (adjustedIconTop + finalIconSize + measuredLabelGap + 16.0);

    // 2. 精确测量相邻两操作控件（如收藏与分享）之间的真实间距（允许 0pt，绝不强行补 14pt）
    CGFloat actionGap = rightStack.spacing >= 0.0 ? rightStack.spacing : 0.0;
    BOOL hasMeasuredGap = NO;
    if (actionContainers.count >= 2) {
        UIView *prevAction = actionContainers[actionContainers.count - 2];
        UIView *lastAction = actionContainers.lastObject;
        if (CGRectGetHeight(prevAction.frame) > 1.0 && CGRectGetHeight(lastAction.frame) > 1.0) {
            CGFloat frameGap = CGRectGetMinY(lastAction.frame) - CGRectGetMaxY(prevAction.frame);
            if (frameGap >= -2.0 && frameGap <= 36.0) {
                actionGap = MAX(0.0, frameGap);
                hasMeasuredGap = YES;
            }
        }
        if (!hasMeasuredGap) {
            if (@available(iOS 11.0, *)) {
                CGFloat customSp = [rightStack customSpacingAfterView:prevAction];
                if (customSp != UIStackViewSpacingUseDefault && customSp != UIStackViewSpacingUseSystem && customSp >= 0.0) {
                    actionGap = customSp;
                    hasMeasuredGap = YES;
                }
            }
        }
    }

    // 3. 插入到最后一个操作按钮（分享）正下方、音乐唱片正上方
    if (!existing) {
        existing = [[DYYYRightStackAutoPlayView alloc] initWithFrame:CGRectZero];
        NSUInteger targetIdx = (lastActionIndex >= 0) ? (NSUInteger)(lastActionIndex + 1) : arranged.count;
        if (musicIndex >= 0 && (NSUInteger)musicIndex < targetIdx) {
            targetIdx = (NSUInteger)musicIndex;
        }
        targetIdx = MIN(targetIdx, rightStack.arrangedSubviews.count);
        [rightStack insertArrangedSubview:existing atIndex:targetIdx];
    }

    // existing 宽度铺满 rightStack，因此其在 rightStack 中 minX=0，localIconCenterX 直接等于 targetMidXInStack
    CGFloat existingMinX = (existing.frame.size.width > 0.0) ? CGRectGetMinX(existing.frame) : 0.0;
    CGFloat localIconCenterX = targetMidXInStack - existingMinX;

    [existing updateContainerWidth:finalContainerWidth
                   containerHeight:finalContainerHeight
                       iconCenterX:localIconCenterX
                           iconTop:adjustedIconTop
                          iconSize:finalIconSize
                          labelGap:measuredLabelGap
                         labelFont:measuredLabelFont];
    [existing refreshIconState];

    // 4. 应用与点赞/收藏/分享完全一致的间距（并保留分享原本与音乐唱片之间的间距）
    if (@available(iOS 11.0, *)) {
        NSNumber *savedAfterShare = objc_getAssociatedObject(anchorView, &kDYYYOriginalShareCustomSpacingKey);
        if (!savedAfterShare) {
            CGFloat origSp = [rightStack customSpacingAfterView:anchorView];
            objc_setAssociatedObject(anchorView, &kDYYYOriginalShareCustomSpacingKey, @(origSp), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            savedAfterShare = @(origSp);
        }
        [rightStack setCustomSpacing:actionGap afterView:anchorView];
        CGFloat origAfterShare = [savedAfterShare doubleValue];
        if (origAfterShare != UIStackViewSpacingUseDefault && origAfterShare != UIStackViewSpacingUseSystem && origAfterShare >= 0.0) {
            [rightStack setCustomSpacing:origAfterShare afterView:existing];
        } else {
            [rightStack setCustomSpacing:actionGap afterView:existing];
        }
    }
}
