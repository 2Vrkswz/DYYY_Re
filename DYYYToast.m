#import "DYYYToast.h"
#import "DYYYUtils.h"

static __weak DYYYToast *gDYYYActiveStatusToast = nil;

@interface DYYYToast ()

@property(nonatomic, strong) UIView *shadowWrapper;
@property(nonatomic, strong) UIVisualEffectView *blurEffectView;
@property(nonatomic, strong) CAGradientLayer *tintGradientLayer;
@property(nonatomic, strong) CALayer *topHighlightLayer;
@property(nonatomic, strong) UIView *iconContainerView;
@property(nonatomic, strong) CAShapeLayer *trackLayer;
@property(nonatomic, strong) CAShapeLayer *progressLayer;
@property(nonatomic, strong) CAShapeLayer *symbolLayer;
@property(nonatomic, strong) UILabel *messageLabel;
@property(nonatomic, assign) CGFloat progress;
@property(nonatomic, assign) BOOL isShowingSuccessAnimation;
@property(nonatomic, assign) BOOL isStatusToast;

@end

@implementation DYYYToast

static const CGFloat kDYYYToastHeight = 34.0;
static const CGFloat kDYYYToastIconSize = 16.0;
static const CGFloat kDYYYToastPadLeft = 11.0;
static const CGFloat kDYYYToastIconGap = 7.0;
static const CGFloat kDYYYToastPadRight = 14.0;

- (instancetype)initWithFrame:(CGRect)frame {
    CGRect boundsFrame = CGRectIsEmpty(frame) ? [UIScreen mainScreen].bounds : frame;
    self = [super initWithFrame:boundsFrame];
    if (self) {
        self.backgroundColor = [UIColor clearColor];
        self.userInteractionEnabled = YES;
        self.isCancelled = NO;
        self.allowSuccessAnimation = NO;
        self.alpha = 0.0;

        CGFloat initWidth = 148.0;
        CGFloat topY = [self resolvedToastOriginY];

        // 外层阴影容器（避免 clipsToBounds 裁掉柔和投影）
        _shadowWrapper = [[UIView alloc] initWithFrame:CGRectMake((CGRectGetWidth(boundsFrame) - initWidth) * 0.5, topY, initWidth, kDYYYToastHeight)];
        _shadowWrapper.backgroundColor = [UIColor clearColor];
        _shadowWrapper.layer.shadowColor = [UIColor blackColor].CGColor;
        _shadowWrapper.layer.shadowOffset = CGSizeMake(0, 6);
        _shadowWrapper.layer.shadowRadius = 12.0;
        _shadowWrapper.layer.shadowOpacity = 0.34;
        [self addSubview:_shadowWrapper];

        // 方案 B · 液态薄雾磨砂胶囊
        _containerView = [[UIView alloc] initWithFrame:_shadowWrapper.bounds];
        _containerView.backgroundColor = [UIColor clearColor];
        _containerView.layer.cornerRadius = kDYYYToastHeight * 0.5;
        _containerView.layer.borderWidth = 0.5;
        _containerView.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.22].CGColor;
        _containerView.clipsToBounds = YES;
        _containerView.userInteractionEnabled = YES;
        [_shadowWrapper addSubview:_containerView];

        UIBlurEffect *blurEffect = [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterialDark];
        _blurEffectView = [[UIVisualEffectView alloc] initWithEffect:blurEffect];
        _blurEffectView.frame = _containerView.bounds;
        _blurEffectView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [_containerView addSubview:_blurEffectView];

        _tintGradientLayer = [CAGradientLayer layer];
        _tintGradientLayer.frame = _containerView.bounds;
        _tintGradientLayer.colors = @[
            (id)[UIColor colorWithRed:46 / 255.0 green:49 / 255.0 blue:58 / 255.0 alpha:0.56].CGColor,
            (id)[UIColor colorWithRed:24 / 255.0 green:26 / 255.0 blue:32 / 255.0 alpha:0.64].CGColor
        ];
        _tintGradientLayer.startPoint = CGPointMake(0.5, 0.0);
        _tintGradientLayer.endPoint = CGPointMake(0.5, 1.0);
        [_containerView.layer addSublayer:_tintGradientLayer];

        // 顶部柔和液态高光细线
        _topHighlightLayer = [CALayer layer];
        _topHighlightLayer.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.26].CGColor;
        [_containerView.layer addSublayer:_topHighlightLayer];

        // 左侧 16x16 纯白极简矢量图标区
        _iconContainerView = [[UIView alloc] initWithFrame:CGRectMake(kDYYYToastPadLeft, (kDYYYToastHeight - kDYYYToastIconSize) * 0.5, kDYYYToastIconSize, kDYYYToastIconSize)];
        _iconContainerView.backgroundColor = [UIColor clearColor];
        [_containerView addSubview:_iconContainerView];

        UIBezierPath *ringPath = [UIBezierPath bezierPathWithArcCenter:CGPointMake(kDYYYToastIconSize * 0.5, kDYYYToastIconSize * 0.5)
                                                                radius:(kDYYYToastIconSize * 0.5 - 1.5)
                                                            startAngle:-M_PI_2
                                                              endAngle:3.0 * M_PI_2
                                                             clockwise:YES];

        _trackLayer = [CAShapeLayer layer];
        _trackLayer.path = ringPath.CGPath;
        _trackLayer.strokeColor = [UIColor colorWithWhite:1.0 alpha:0.22].CGColor;
        _trackLayer.fillColor = [UIColor clearColor].CGColor;
        _trackLayer.lineWidth = 1.85;
        _trackLayer.lineCap = kCALineCapRound;
        [_iconContainerView.layer addSublayer:_trackLayer];

        _progressLayer = [CAShapeLayer layer];
        _progressLayer.path = ringPath.CGPath;
        _progressLayer.strokeColor = [UIColor colorWithWhite:1.0 alpha:0.95].CGColor;
        _progressLayer.fillColor = [UIColor clearColor].CGColor;
        _progressLayer.lineWidth = 1.85;
        _progressLayer.lineCap = kCALineCapRound;
        _progressLayer.strokeEnd = 0.0;
        [_iconContainerView.layer addSublayer:_progressLayer];

        _symbolLayer = [CAShapeLayer layer];
        _symbolLayer.fillColor = nil;
        _symbolLayer.strokeColor = [UIColor colorWithWhite:1.0 alpha:0.96].CGColor;
        _symbolLayer.lineWidth = 2.0;
        _symbolLayer.lineCap = kCALineCapRound;
        _symbolLayer.lineJoin = kCALineJoinRound;
        _symbolLayer.strokeEnd = 0.0;
        _symbolLayer.opacity = 0.0;
        [_iconContainerView.layer addSublayer:_symbolLayer];

        _messageLabel = [[UILabel alloc] init];
        _messageLabel.font = [UIFont monospacedDigitSystemFontOfSize:13.0 weight:UIFontWeightMedium];
        _messageLabel.textColor = [UIColor colorWithWhite:1.0 alpha:0.96];
        _messageLabel.textAlignment = NSTextAlignmentLeft;
        _messageLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        _messageLabel.text = @"下载中 0%";
        [_containerView addSubview:_messageLabel];

        UITapGestureRecognizer *tapGesture = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleTap:)];
        [_containerView addGestureRecognizer:tapGesture];

        [self updateLayoutForCurrentTextAnimated:NO];
    }
    return self;
}

- (CGFloat)resolvedToastOriginY {
    CGFloat safeTop = 47.0;
    UIWindow *win = [DYYYUtils getActiveWindow] ?: UIApplication.sharedApplication.windows.firstObject;
    if (win) {
        safeTop = MAX(win.safeAreaInsets.top, 20.0);
    }
    // 贴合顶部导航栏（荆州/关注/推荐）下方，清朗不挡主体画面
    return safeTop + 52.0;
}

- (void)updateLayoutForCurrentTextAnimated:(BOOL)animated {
    CGFloat screenW = CGRectGetWidth(self.bounds) > 0 ? CGRectGetWidth(self.bounds) : CGRectGetWidth([UIScreen mainScreen].bounds);
    CGFloat maxPillW = MAX(140.0, screenW - 48.0);
    CGFloat maxTextW = maxPillW - kDYYYToastPadLeft - kDYYYToastIconSize - kDYYYToastIconGap - kDYYYToastPadRight;

    NSString *text = self.messageLabel.text ?: @"";
    NSDictionary *attrs = @{NSFontAttributeName : self.messageLabel.font};
    CGFloat textW = ceil([text boundingRectWithSize:CGSizeMake(maxTextW, kDYYYToastHeight)
                                            options:NSStringDrawingUsesLineFragmentOrigin | NSStringDrawingUsesFontLeading
                                         attributes:attrs
                                            context:nil].size.width);
    textW = MIN(MAX(textW, 44.0), maxTextW);

    CGFloat pillW = kDYYYToastPadLeft + kDYYYToastIconSize + kDYYYToastIconGap + textW + kDYYYToastPadRight;
    CGFloat topY = [self resolvedToastOriginY];

    void (^applyLayout)(void) = ^{
        self.shadowWrapper.frame = CGRectMake((screenW - pillW) * 0.5, topY, pillW, kDYYYToastHeight);
        self.containerView.frame = self.shadowWrapper.bounds;
        self.blurEffectView.frame = self.containerView.bounds;

        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        self.tintGradientLayer.frame = self.containerView.bounds;
        self.topHighlightLayer.frame = CGRectMake(14.0, 0.5, MAX(0.0, pillW - 28.0), 0.5);
        self.shadowWrapper.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:self.shadowWrapper.bounds
                                                                         cornerRadius:kDYYYToastHeight * 0.5].CGPath;
        [CATransaction commit];

        self.iconContainerView.frame = CGRectMake(kDYYYToastPadLeft, (kDYYYToastHeight - kDYYYToastIconSize) * 0.5, kDYYYToastIconSize, kDYYYToastIconSize);
        self.messageLabel.frame = CGRectMake(kDYYYToastPadLeft + kDYYYToastIconSize + kDYYYToastIconGap, 0.0, textW + 2.0, kDYYYToastHeight);
    };

    if (animated) {
        [UIView animateWithDuration:0.20 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:applyLayout completion:nil];
    } else {
        applyLayout();
    }
}

- (UIBezierPath *)checkmarkPath {
    CGFloat s = kDYYYToastIconSize;
    UIBezierPath *path = [UIBezierPath bezierPath];
    [path moveToPoint:CGPointMake(s * 0.16, s * 0.53)];
    [path addLineToPoint:CGPointMake(s * 0.40, s * 0.77)];
    [path addLineToPoint:CGPointMake(s * 0.85, s * 0.25)];
    return path;
}

- (UIBezierPath *)crossPath {
    CGFloat s = kDYYYToastIconSize;
    UIBezierPath *path = [UIBezierPath bezierPath];
    [path moveToPoint:CGPointMake(s * 0.24, s * 0.24)];
    [path addLineToPoint:CGPointMake(s * 0.76, s * 0.76)];
    [path moveToPoint:CGPointMake(s * 0.76, s * 0.24)];
    [path addLineToPoint:CGPointMake(s * 0.24, s * 0.76)];
    return path;
}

- (void)animateAppear {
    self.alpha = 0.0;
    self.shadowWrapper.transform = CGAffineTransformConcat(CGAffineTransformMakeScale(0.92, 0.92), CGAffineTransformMakeTranslation(0, -8.0));
    [UIView animateWithDuration:0.34
                          delay:0.0
         usingSpringWithDamping:0.78
          initialSpringVelocity:0.65
                        options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionCurveEaseOut
                     animations:^{
                         self.alpha = 1.0;
                         self.shadowWrapper.transform = CGAffineTransformIdentity;
                     }
                     completion:nil];
}

- (void)animateDisappearWithCompletion:(void (^)(void))completion {
    [UIView animateWithDuration:0.20
                          delay:0.0
                        options:UIViewAnimationOptionCurveEaseIn
                     animations:^{
                         self.alpha = 0.0;
                         self.shadowWrapper.transform = CGAffineTransformConcat(CGAffineTransformMakeScale(0.95, 0.95), CGAffineTransformMakeTranslation(0, -6.0));
                     }
                     completion:^(__unused BOOL finished) {
                         [self removeFromSuperview];
                         if (completion) {
                             completion();
                         }
                     }];
}

- (void)playSymbolDrawWithPath:(UIBezierPath *)path isSuccess:(BOOL)isSuccess holdDuration:(NSTimeInterval)holdDuration completion:(void (^)(void))completion {
    self.trackLayer.opacity = 0.0;
    self.progressLayer.opacity = 0.0;

    self.symbolLayer.path = path.CGPath;
    self.symbolLayer.strokeColor = isSuccess ? [UIColor colorWithWhite:1.0 alpha:0.96].CGColor : [UIColor colorWithWhite:1.0 alpha:0.84].CGColor;
    self.symbolLayer.opacity = 1.0;
    self.symbolLayer.strokeEnd = 0.0;

    CABasicAnimation *draw = [CABasicAnimation animationWithKeyPath:@"strokeEnd"];
    draw.fromValue = @0.0;
    draw.toValue = @1.0;
    draw.duration = 0.22;
    draw.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
    self.symbolLayer.strokeEnd = 1.0;
    [self.symbolLayer addAnimation:draw forKey:@"dyyySymbolDraw"];

    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"DYYYHapticFeedbackEnabled"]) {
        UINotificationFeedbackGenerator *gen = [[UINotificationFeedbackGenerator alloc] init];
        [gen notificationOccurred:isSuccess ? UINotificationFeedbackTypeSuccess : UINotificationFeedbackTypeError];
    }

    [UIView animateWithDuration:0.16
                          delay:0.06
         usingSpringWithDamping:0.65
          initialSpringVelocity:0.75
                        options:UIViewAnimationOptionCurveEaseOut
                     animations:^{
                         self.iconContainerView.transform = CGAffineTransformMakeScale(1.12, 1.12);
                     }
                     completion:^(__unused BOOL finished) {
                         [UIView animateWithDuration:0.16 animations:^{
                             self.iconContainerView.transform = CGAffineTransformIdentity;
                         }];
                     }];

    __weak __typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(holdDuration * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        __strong __typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf || !strongSelf.superview) {
            if (completion) completion();
            return;
        }
        [strongSelf animateDisappearWithCompletion:completion];
    });
}

#pragma mark - Public API

- (void)setProgress:(float)progress {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self setProgress:progress];
        });
        return;
    }

    progress = MAX(0.0f, MIN(1.0f, progress));
    _progress = progress;
    _progressLayer.strokeEnd = progress;

    int percentage = (int)(progress * 100.0f);
    self.messageLabel.text = [NSString stringWithFormat:@"下载中 %d%%", percentage];
    [self updateLayoutForCurrentTextAnimated:NO];
}

- (void)show {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self show];
        });
        return;
    }

    UIWindow *window = [DYYYUtils getActiveWindow] ?: UIApplication.sharedApplication.windows.firstObject;
    if (!window) {
        return;
    }

    self.frame = window.bounds;
    [self updateLayoutForCurrentTextAnimated:NO];
    [window addSubview:self];
    [self animateAppear];
}

- (void)dismiss {
    void (^dismissBlock)(void) = ^{
        if (self.isCancelled) {
            [self showCancelAnimation:nil];
            return;
        }
        if (self.allowSuccessAnimation) {
            if (!self.isShowingSuccessAnimation) {
                self.isShowingSuccessAnimation = YES;
                [self showSuccessAnimation:nil];
            }
            return;
        }
        [self animateDisappearWithCompletion:nil];
    };

    if ([NSThread isMainThread]) {
        dismissBlock();
    } else {
        dispatch_async(dispatch_get_main_queue(), dismissBlock);
    }
}

- (void)handleTap:(UITapGestureRecognizer *)gesture {
    self.isCancelled = YES;
    if (self.cancelBlock) {
        self.cancelBlock();
    }
    [self dismiss];
}

- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    if (self.hidden || self.alpha < 0.01) {
        return nil;
    }
    CGPoint containerPoint = [self convertPoint:point toView:self.containerView];
    if ([self.containerView pointInside:containerPoint withEvent:event]) {
        return [super hitTest:point withEvent:event];
    }
    return nil;
}

- (void)showSuccessAnimation:(void (^)(void))completion {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self showSuccessAnimation:completion];
        });
        return;
    }

    [self setProgress:1.0f];
    [UIView transitionWithView:self.messageLabel
                      duration:0.18
                       options:UIViewAnimationOptionTransitionCrossDissolve
                    animations:^{
                        self.messageLabel.text = @"下载完成";
                    }
                    completion:nil];
    [self updateLayoutForCurrentTextAnimated:YES];
    [self playSymbolDrawWithPath:[self checkmarkPath] isSuccess:YES holdDuration:1.25 completion:completion];
}

- (void)showCancelAnimation:(void (^)(void))completion {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self showCancelAnimation:completion];
        });
        return;
    }

    [UIView transitionWithView:self.messageLabel
                      duration:0.18
                       options:UIViewAnimationOptionTransitionCrossDissolve
                    animations:^{
                        self.messageLabel.text = @"已取消下载";
                    }
                    completion:nil];
    [self updateLayoutForCurrentTextAnimated:YES];
    [self playSymbolDrawWithPath:[self crossPath] isSuccess:NO holdDuration:1.15 completion:completion];
}

+ (void)showSuccessToastWithMessage:(NSString *)message {
    void (^present)(void) = ^{
        DYYYToast *toast = [[DYYYToast alloc] initWithFrame:[UIScreen mainScreen].bounds];
        [toast showSuccessToastWithMessage:message completion:nil];
    };
    if ([NSThread isMainThread]) {
        present();
    } else {
        dispatch_async(dispatch_get_main_queue(), present);
    }
}

- (void)showSuccessToastWithMessage:(NSString *)message completion:(void (^)(void))completion {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self showSuccessToastWithMessage:message completion:completion];
        });
        return;
    }

    UIWindow *window = [DYYYUtils getActiveWindow] ?: UIApplication.sharedApplication.windows.firstObject;
    if (!window) {
        return;
    }

    // 连续触发状态提醒时立即收起上一条，避免视觉叠层
    DYYYToast *prev = gDYYYActiveStatusToast;
    if (prev && prev != self && prev.superview) {
        [prev removeFromSuperview];
    }
    self.isStatusToast = YES;
    gDYYYActiveStatusToast = self;

    for (UIGestureRecognizer *gesture in [self.containerView.gestureRecognizers copy]) {
        [self.containerView removeGestureRecognizer:gesture];
    }

    self.frame = window.bounds;
    self.messageLabel.text = message.length > 0 ? message : @"操作成功";
    self.trackLayer.opacity = 0.0;
    self.progressLayer.opacity = 0.0;
    [self updateLayoutForCurrentTextAnimated:NO];

    [window addSubview:self];
    [self animateAppear];

    __weak __typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        __strong __typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf || !strongSelf.superview) {
            return;
        }
        [strongSelf playSymbolDrawWithPath:[strongSelf checkmarkPath] isSuccess:YES holdDuration:1.35 completion:completion];
    });
}

@end
