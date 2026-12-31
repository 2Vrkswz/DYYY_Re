#import "DYYYAboutDialogView.h"
#import "DYYYDonateQRCodes.h"
#import "DYYYUtils.h"

@implementation DYYYAboutDialogView

- (instancetype)initWithTitle:(NSString *)title message:(NSString *)message {
    if (self = [super initWithFrame:UIScreen.mainScreen.bounds]) {
        self.backgroundColor = [UIColor colorWithWhite:0 alpha:0.2];

        // 判断当前深色/浅色模式
        BOOL isDarkMode = [DYYYUtils isDarkMode];

        // 创建模糊效果视图 - 根据模式调整效果样式
        self.blurView = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:isDarkMode ? UIBlurEffectStyleDark : UIBlurEffectStyleLight]];
        self.blurView.frame = self.bounds;
        self.blurView.alpha = isDarkMode ? 0.3 : 0.2;
        [self addSubview:self.blurView];

        // 计算文本高度，动态调整弹窗高度
        UIFont *messageFont = [UIFont systemFontOfSize:15];
        CGSize constraintSize = CGSizeMake(260, CGFLOAT_MAX);
        NSAttributedString *attributedMessage = [[NSAttributedString alloc] initWithString:message attributes:@{NSFontAttributeName : messageFont}];
        CGRect textRect = [attributedMessage boundingRectWithSize:constraintSize options:NSStringDrawingUsesLineFragmentOrigin context:nil];

        CGFloat textHeight = textRect.size.height;
        CGFloat maxTextHeight = 320;
        CGFloat titleHeight = 44;
        CGFloat buttonHeight = 58;
        CGFloat buttonPadding = 28;
        CGFloat actualTextHeight = MIN(textHeight, maxTextHeight);
        CGFloat contentHeight = titleHeight + actualTextHeight + buttonHeight + buttonPadding;
        BOOL needsScrolling = textHeight > maxTextHeight;

        // 创建内容视图 - 根据模式选择背景色
        self.contentView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 300, contentHeight)];
        self.contentView.center = CGPointMake(self.frame.size.width / 2, self.frame.size.height / 2);
        self.contentView.backgroundColor = isDarkMode ? [UIColor colorWithRed:30 / 255.0 green:30 / 255.0 blue:30 / 255.0 alpha:1.0] : [UIColor whiteColor];
        self.contentView.layer.cornerRadius = 12;
        self.contentView.layer.masksToBounds = YES;
        self.contentView.alpha = 0;
        self.contentView.transform = CGAffineTransformMakeScale(0.8, 0.8);
        [self addSubview:self.contentView];

        // 标题 - 根据模式调整文本颜色
        self.titleLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 20, 260, 24)];
        self.titleLabel.text = title;
        self.titleLabel.textColor =
            isDarkMode ? [UIColor colorWithRed:230 / 255.0 green:230 / 255.0 blue:235 / 255.0 alpha:1.0] : [UIColor colorWithRed:45 / 255.0 green:47 / 255.0 blue:56 / 255.0 alpha:1.0];
        self.titleLabel.textAlignment = NSTextAlignmentCenter;
        self.titleLabel.font = [UIFont systemFontOfSize:18 weight:UIFontWeightMedium];
        [self.contentView addSubview:self.titleLabel];

        // 消息内容 - 适配深色模式
        self.messageTextView = [[UITextView alloc] initWithFrame:CGRectMake(20, 54, 260, (contentHeight - buttonHeight - 54))];
        self.messageTextView.backgroundColor = self.contentView.backgroundColor;
        self.messageTextView.font = messageFont;
        self.messageTextView.editable = NO;
        self.messageTextView.scrollEnabled = needsScrolling;
        self.messageTextView.showsVerticalScrollIndicator = needsScrolling;
        self.messageTextView.dataDetectorTypes = UIDataDetectorTypeLink;
        self.messageTextView.selectable = YES;

        // 创建段落样式并设置居中对齐
        NSMutableParagraphStyle *paragraphStyle = [[NSMutableParagraphStyle alloc] init];
        paragraphStyle.alignment = NSTextAlignmentCenter;
        NSMutableAttributedString *attributedString = [[NSMutableAttributedString alloc] initWithString:message];
        [attributedString addAttribute:NSParagraphStyleAttributeName value:paragraphStyle range:NSMakeRange(0, message.length)];
        [attributedString addAttribute:NSFontAttributeName
                                 value:messageFont  // 使用自定义的 messageFont
                                 range:NSMakeRange(0, message.length)];

        // 根据模式设置整体文本颜色
        UIColor *messageTextColor =
            isDarkMode ? [UIColor colorWithRed:180 / 255.0 green:180 / 255.0 blue:185 / 255.0 alpha:1.0] : [UIColor colorWithRed:124 / 255.0 green:124 / 255.0 blue:130 / 255.0 alpha:1.0];
        [attributedString addAttribute:NSForegroundColorAttributeName value:messageTextColor range:NSMakeRange(0, message.length)];

        // 保持链接设置
        NSRange telegramRange = [message rangeOfString:@"Telegram @vita_app"];
        if (telegramRange.location != NSNotFound) {
            [attributedString addAttribute:NSLinkAttributeName value:@"https://t.me/vita_app" range:telegramRange];
        }

        NSRange githubRange = [message rangeOfString:@"仓库地址 Wtrwx/DYYY"];
        if (githubRange.location != NSNotFound) {
            [attributedString addAttribute:NSLinkAttributeName value:@"https://github.com/Wtrwx/DYYY" range:githubRange];
        }

        NSRange huamiGithubRange = [message rangeOfString:@"开源地址 huami1314/DYYY"];
        if (huamiGithubRange.location != NSNotFound) {
            [attributedString addAttribute:NSLinkAttributeName value:@"https://github.com/huami1314/DYYY" range:huamiGithubRange];
        }
        NSRange zaneTGChannel = [message rangeOfString:@"适配发布频道 @Zanedev_1"];
        if (zaneTGChannel.location != NSNotFound) {
            [attributedString addAttribute:NSLinkAttributeName value:@"https://t.me/Zanedev_1" range:zaneTGChannel];
        }
        NSRange huamiTGGroup = [message rangeOfString:@"Telegram @huamidev"];
        if (huamiTGGroup.location != NSNotFound) {
            [attributedString addAttribute:NSLinkAttributeName value:@"https://t.me/huamidev" range:huamiTGGroup];
        }
        NSRange cookieoddRange = [message rangeOfString:@"cookieodd"];
        if (cookieoddRange.location != NSNotFound) {
            [attributedString addAttribute:NSLinkAttributeName value:@"https://github.com/cookieodd" range:cookieoddRange];
        }
        NSRange audioTweakRange = [message rangeOfString:@"AWECommentAudioTweak"];
        if (audioTweakRange.location != NSNotFound) {
            [attributedString addAttribute:NSLinkAttributeName value:@"https://github.com/cookieodd/AWECommentAudioTweak" range:audioTweakRange];
        }
        self.messageTextView.attributedText = attributedString;

        // 设置链接颜色
        self.messageTextView.linkTextAttributes = @{
            NSForegroundColorAttributeName : [UIColor colorWithRed:11 / 255.0 green:223 / 255.0 blue:154 / 255.0 alpha:1.0],  // #0BDF9A 链接颜色保持不变
            NSUnderlineStyleAttributeName : @(NSUnderlineStyleSingle)
        };

        [self.contentView addSubview:self.messageTextView];

        // 添加内容和按钮之间的分割线，调整位置和颜色
        UIView *contentButtonSeparator = [[UIView alloc] initWithFrame:CGRectMake(0, contentHeight - buttonHeight, 300, 0.5)];
        contentButtonSeparator.backgroundColor =
            isDarkMode ? [UIColor colorWithRed:60 / 255.0 green:60 / 255.0 blue:60 / 255.0 alpha:1.0] : [UIColor colorWithRed:230 / 255.0 green:230 / 255.0 blue:230 / 255.0 alpha:1.0];
        [self.contentView addSubview:contentButtonSeparator];

        // 确认按钮 - 根据模式调整颜色
        self.confirmButton = [UIButton buttonWithType:UIButtonTypeSystem];
        self.confirmButton.frame = CGRectMake(0, contentHeight - buttonHeight + 0.5, 300, 53);
        self.confirmButton.backgroundColor = [UIColor clearColor];
        [self.confirmButton setTitle:@"确定" forState:UIControlStateNormal];
        UIColor *confirmButtonColor =
            isDarkMode ? [UIColor colorWithRed:230 / 255.0 green:230 / 255.0 blue:235 / 255.0 alpha:1.0] : [UIColor colorWithRed:45 / 255.0 green:47 / 255.0 blue:56 / 255.0 alpha:1.0];
        [self.confirmButton setTitleColor:confirmButtonColor forState:UIControlStateNormal];
        [self.confirmButton addTarget:self action:@selector(confirmTapped) forControlEvents:UIControlEventTouchUpInside];
        [self.contentView addSubview:self.confirmButton];
    }
    return self;
}

- (void)show {
    UIWindow *window = [DYYYUtils getActiveWindow];
    if (!window) {
        window = UIApplication.sharedApplication.windows.firstObject;
    }
    if (!window) {
        return;
    }
    [window addSubview:self];

    [UIView animateWithDuration:0.12
                     animations:^{
                       self.contentView.alpha = 1.0;
                       self.contentView.transform = CGAffineTransformIdentity;
                     }];
}

- (void)dismiss {
    [UIView animateWithDuration:0.1
        animations:^{
          self.contentView.alpha = 0;
          self.contentView.transform = CGAffineTransformMakeScale(0.8, 0.8);
          self.blurView.alpha = 0;
        }
        completion:^(BOOL finished) {
          [self removeFromSuperview];
        }];
}

- (void)confirmTapped {
    if (self.onConfirm) {
        self.onConfirm();
    }
    [self dismiss];
}

@end

@interface DYYYDonateDialogView ()
@property(nonatomic, strong) UIVisualEffectView *blurView;
@property(nonatomic, strong) UIView *contentView;
@property(nonatomic, strong) UISegmentedControl *channelSegment;
@property(nonatomic, strong) UIImageView *qrImageView;
@property(nonatomic, strong) UILabel *hintLabel;
@property(nonatomic, strong) UIImage *wechatImage;
@property(nonatomic, strong) UIImage *alipayImage;
@end

@implementation DYYYDonateDialogView

+ (void)show {
    DYYYDonateDialogView *dialog = [[DYYYDonateDialogView alloc] initWithFrame:UIScreen.mainScreen.bounds];
    [dialog show];
}

- (instancetype)initWithFrame:(CGRect)frame {
    if (self = [super initWithFrame:frame]) {
        self.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.25];
        BOOL isDarkMode = [DYYYUtils isDarkMode];

        self.blurView = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:isDarkMode ? UIBlurEffectStyleDark : UIBlurEffectStyleLight]];
        self.blurView.frame = self.bounds;
        self.blurView.alpha = isDarkMode ? 0.35 : 0.25;
        [self addSubview:self.blurView];

        UITapGestureRecognizer *bgTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleBgTap:)];
        [self addGestureRecognizer:bgTap];

        NSData *wechatData = [NSData dataWithBytesNoCopy:(void *)kDYYYDonateWeChatQRData length:kDYYYDonateWeChatQRData_len freeWhenDone:NO];
        NSData *alipayData = [NSData dataWithBytesNoCopy:(void *)kDYYYDonateAlipayQRData length:kDYYYDonateAlipayQRData_len freeWhenDone:NO];
        self.wechatImage = [UIImage imageWithData:wechatData];
        self.alipayImage = [UIImage imageWithData:alipayData];

        CGFloat cardW = 304.0;
        CGFloat cardH = 420.0;
        self.contentView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, cardW, cardH)];
        self.contentView.center = CGPointMake(self.bounds.size.width * 0.5, self.bounds.size.height * 0.5);
        self.contentView.backgroundColor = isDarkMode ? [UIColor colorWithRed:30 / 255.0 green:30 / 255.0 blue:32 / 255.0 alpha:1.0] : [UIColor whiteColor];
        self.contentView.layer.cornerRadius = 16.0;
        self.contentView.layer.masksToBounds = YES;
        self.contentView.alpha = 0.0;
        self.contentView.transform = CGAffineTransformMakeScale(0.86, 0.86);
        [self addSubview:self.contentView];

        UILabel *titleLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 18, cardW - 40, 24)];
        titleLabel.text = @"投喂一下";
        titleLabel.textAlignment = NSTextAlignmentCenter;
        titleLabel.font = [UIFont systemFontOfSize:18 weight:UIFontWeightSemibold];
        titleLabel.textColor = isDarkMode ? [UIColor colorWithWhite:0.94 alpha:1.0] : [UIColor colorWithRed:32 / 255.0 green:34 / 255.0 blue:42 / 255.0 alpha:1.0];
        [self.contentView addSubview:titleLabel];

        UILabel *subLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 44, cardW - 40, 18)];
        subLabel.text = @"开源不易，感谢支持与鼓励";
        subLabel.textAlignment = NSTextAlignmentCenter;
        subLabel.font = [UIFont systemFontOfSize:12.5];
        subLabel.textColor = isDarkMode ? [UIColor colorWithWhite:0.65 alpha:1.0] : [UIColor colorWithWhite:0.48 alpha:1.0];
        [self.contentView addSubview:subLabel];

        self.channelSegment = [[UISegmentedControl alloc] initWithItems:@[ @"微信赞赏", @"支付宝赞赏" ]];
        self.channelSegment.frame = CGRectMake(28, 72, cardW - 56, 32);
        self.channelSegment.selectedSegmentIndex = 0;
        [self.channelSegment addTarget:self action:@selector(segmentChanged:) forControlEvents:UIControlEventValueChanged];
        [self.contentView addSubview:self.channelSegment];

        // 纯白圆角底托，保证深色模式下二维码依然高对比度秒扫
        UIView *qrWrapper = [[UIView alloc] initWithFrame:CGRectMake((cardW - 220) * 0.5, 116, 220, 220)];
        qrWrapper.backgroundColor = [UIColor whiteColor];
        qrWrapper.layer.cornerRadius = 12.0;
        qrWrapper.layer.masksToBounds = YES;
        qrWrapper.layer.borderWidth = 0.5;
        qrWrapper.layer.borderColor = [UIColor colorWithWhite:0.0 alpha:0.08].CGColor;
        [self.contentView addSubview:qrWrapper];

        self.qrImageView = [[UIImageView alloc] initWithFrame:CGRectMake(10, 10, 200, 200)];
        self.qrImageView.contentMode = UIViewContentModeScaleAspectFit;
        self.qrImageView.image = self.wechatImage;
        [qrWrapper addSubview:self.qrImageView];

        self.hintLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 344, cardW - 40, 18)];
        self.hintLabel.text = @"保存后打开微信扫一扫赞赏";
        self.hintLabel.textAlignment = NSTextAlignmentCenter;
        self.hintLabel.font = [UIFont systemFontOfSize:12];
        self.hintLabel.textColor = isDarkMode ? [UIColor colorWithWhite:0.65 alpha:1.0] : [UIColor colorWithWhite:0.48 alpha:1.0];
        [self.contentView addSubview:self.hintLabel];

        UIView *hSep = [[UIView alloc] initWithFrame:CGRectMake(0, cardH - 49.5, cardW, 0.5)];
        hSep.backgroundColor = isDarkMode ? [UIColor colorWithWhite:1.0 alpha:0.12] : [UIColor colorWithWhite:0.0 alpha:0.10];
        [self.contentView addSubview:hSep];

        UIView *vSep = [[UIView alloc] initWithFrame:CGRectMake(cardW * 0.5, cardH - 49.0, 0.5, 49.0)];
        vSep.backgroundColor = hSep.backgroundColor;
        [self.contentView addSubview:vSep];

        UIButton *closeBtn = [UIButton buttonWithType:UIButtonTypeSystem];
        closeBtn.frame = CGRectMake(0, cardH - 49.0, cardW * 0.5, 49.0);
        [closeBtn setTitle:@"关闭" forState:UIControlStateNormal];
        closeBtn.titleLabel.font = [UIFont systemFontOfSize:15.5 weight:UIFontWeightRegular];
        [closeBtn setTitleColor:isDarkMode ? [UIColor colorWithWhite:0.75 alpha:1.0] : [UIColor colorWithWhite:0.40 alpha:1.0] forState:UIControlStateNormal];
        [closeBtn addTarget:self action:@selector(dismiss) forControlEvents:UIControlEventTouchUpInside];
        [self.contentView addSubview:closeBtn];

        UIButton *saveBtn = [UIButton buttonWithType:UIButtonTypeSystem];
        saveBtn.frame = CGRectMake(cardW * 0.5, cardH - 49.0, cardW * 0.5, 49.0);
        [saveBtn setTitle:@"保存收款码" forState:UIControlStateNormal];
        saveBtn.titleLabel.font = [UIFont systemFontOfSize:15.5 weight:UIFontWeightSemibold];
        [saveBtn setTitleColor:[UIColor colorWithRed:11 / 255.0 green:223 / 255.0 blue:154 / 255.0 alpha:1.0] forState:UIControlStateNormal];
        [saveBtn addTarget:self action:@selector(saveQRTapped) forControlEvents:UIControlEventTouchUpInside];
        [self.contentView addSubview:saveBtn];
    }
    return self;
}

- (void)handleBgTap:(UITapGestureRecognizer *)gr {
    CGPoint loc = [gr locationInView:self];
    if (!CGRectContainsPoint(self.contentView.frame, loc)) {
        [self dismiss];
    }
}

- (void)segmentChanged:(UISegmentedControl *)seg {
    BOOL isWeChat = (seg.selectedSegmentIndex == 0);
    self.qrImageView.image = isWeChat ? self.wechatImage : self.alipayImage;
    self.hintLabel.text = isWeChat ? @"保存后打开微信扫一扫赞赏" : @"保存后打开支付宝扫一扫赞赏";
}

- (void)saveQRTapped {
    UIImage *img = (self.channelSegment.selectedSegmentIndex == 0) ? self.wechatImage : self.alipayImage;
    if (!img) {
        [DYYYUtils showToast:@"收款码加载失败"];
        return;
    }
    UIImageWriteToSavedPhotosAlbum(img, self, @selector(image:didFinishSavingWithError:contextInfo:), NULL);
}

- (void)image:(UIImage *)image didFinishSavingWithError:(NSError *)error contextInfo:(void *)contextInfo {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (error) {
            [DYYYUtils showToast:@"保存失败，请检查相册权限"];
        } else {
            NSString *name = (self.channelSegment.selectedSegmentIndex == 0) ? @"微信收款码" : @"支付宝收款码";
            [DYYYUtils showToast:[NSString stringWithFormat:@"已保存%@到相册，感谢投喂！", name]];
        }
    });
}

- (void)show {
    UIWindow *window = [DYYYUtils getActiveWindow] ?: UIApplication.sharedApplication.windows.firstObject;
    if (!window) {
        return;
    }
    [window addSubview:self];
    [UIView animateWithDuration:0.18
                          delay:0.0
         usingSpringWithDamping:0.86
          initialSpringVelocity:0.6
                        options:UIViewAnimationOptionCurveEaseOut
                     animations:^{
                         self.contentView.alpha = 1.0;
                         self.contentView.transform = CGAffineTransformIdentity;
                     }
                     completion:nil];
}

- (void)dismiss {
    [UIView animateWithDuration:0.14
                     animations:^{
                         self.contentView.alpha = 0.0;
                         self.contentView.transform = CGAffineTransformMakeScale(0.86, 0.86);
                         self.blurView.alpha = 0.0;
                     }
                     completion:^(__unused BOOL finished) {
                         [self removeFromSuperview];
                     }];
}

@end
