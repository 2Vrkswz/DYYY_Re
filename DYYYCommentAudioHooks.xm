// 评论区语音替换与 AI 配音集成模块（源自开源项目 cookieodd/AWECommentAudioTweak）
// 适配抖音 iOS 41.7.0，由 DYYY 开关「DYYYEnableCommentAudioReplace」统一控制

#import "CommentAudio/AWECAHeaders.h"
#import "CommentAudio/AWECAUtils.h"
#import "CommentAudio/AWECADownloadManager.h"
#import "CommentAudio/AWECAAudioReplacer.h"
#import "CommentAudio/AWECACommentHeaderButton.h"
#import "CommentAudio/AWECARecordEnhance.h"
#import <objc/runtime.h>
#import <objc/message.h>

static inline BOOL DYYYIsCommentAudioReplaceEnabled(void) {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"DYYYEnableCommentAudioReplace"];
}

#ifdef __cplusplus
extern "C" {
#endif

void DYYYRefreshCommentAudioReplaceState(void) {
    [AWECARecordEnhance refreshStatusDots];
    AWECARefreshCommentHeaderButtons();
}

void DYYYOpenCommentAudioPanel(UIViewController *hostVC) {
    UIViewController *targetVC = hostVC ?: [AWECAUtils topViewController];
    if (targetVC) {
        AWECAPresentAudioPickerFromViewController(targetVC);
    }
}

#ifdef __cplusplus
}
#endif

static void DYYYSetupCommentAudioIconElementHook(void);
static void DYYYSetupCommentAudioInputElementHook(void);

// 1. 录音结束替换
%hook AWECommentAudioRecorderController

- (void)audioRecorderStartRecord:(id)recorder error:(id)error {
    %orig;
    if (!DYYYIsCommentAudioReplaceEnabled()) {
        return;
    }
    if (!error) {
        [[AWECARecordEnhance shared] markCommentTakeStarted];
    }
}

- (void)clear {
    if (DYYYIsCommentAudioReplaceEnabled()) {
        [[AWECARecordEnhance shared] markCommentTakeCancelled];
    }
    %orig;
}

- (void)audioRecorderDidFinishRecording:(id)recorder success:(BOOL)success error:(id)error {
    if (!DYYYIsCommentAudioReplaceEnabled()) {
        %orig;
        return;
    }

    NSString *path = self.audioFilePath.length ? self.audioFilePath : self.recorder.url.path;
    AWECARecordEnhance *enhance = [AWECARecordEnhance shared];

    if (success && enhance.enhanceEnabled && enhance.armed && ![enhance shouldRunForCommentRecording]) {
        [AWECAUtils showToast:@"请先填写火山 API Key"];
        %orig;
        return;
    }

    if (success && [enhance shouldRunForCommentRecording] && path.length) {
        [enhance beginIfNeededAtPath:path];
        %orig;
        return;
    }

    if (success && [enhance shouldSkipStickyReplaceForPath:path]) {
        %orig;
        return;
    }

    if (success && [AWECAAudioReplacer shared].enabled) {
        NSString *recorderURL = self.recorder.url.path;
        %orig;
        NSString *pathAfter = self.audioFilePath;

        if (pathAfter.length > 0) {
            [[AWECAAudioReplacer shared] replaceAudioAtPath:pathAfter];
        } else if (recorderURL.length > 0) {
            [[AWECAAudioReplacer shared] replaceAudioAtPath:recorderURL];
        }
        [AWECAUtils showToast:@"语音已替换"];
    } else {
        %orig;
    }
}

- (void)setAudioFilePath:(NSString *)audioFilePath {
    %orig;
    if (!DYYYIsCommentAudioReplaceEnabled() || !audioFilePath.length) {
        return;
    }
    if ([[AWECARecordEnhance shared] shouldSkipStickyReplaceForPath:audioFilePath]) {
        return;
    }
    if (![AWECAAudioReplacer shared].enabled) {
        return;
    }
    if ([[NSFileManager defaultManager] fileExistsAtPath:audioFilePath]) {
        [[AWECAAudioReplacer shared] replaceAudioAtPath:audioFilePath];
    }
}

%end

// 2. 播放评论语音时缓存 CDN 地址（用于长按保存入本地语音库）
%hook AWECommentAudioPlayerManager

- (void)playAudioWithVideoModel:(id)videoModel startTime:(double)startTime audioEffectExternInfo:(id)info {
    if (DYYYIsCommentAudioReplaceEnabled() && videoModel && [videoModel isKindOfClass:[NSString class]]) {
        [[AWECADownloadManager shared] parseAndCacheVideoModelJSON:(NSString *)videoModel];
    }
    %orig;
}

- (void)playAudioWithVideoModel:(id)videoModel startTime:(double)startTime {
    if (DYYYIsCommentAudioReplaceEnabled() && videoModel && [videoModel isKindOfClass:[NSString class]]) {
        [[AWECADownloadManager shared] parseAndCacheVideoModelJSON:(NSString *)videoModel];
    }
    %orig;
}

%end

// 3. 长按语音评论弹出保存至语音库对话框
%hook AWECommentLongPressPanelAdaptar

- (void)showLongPressPanelWithParam:(id)param config:(id)config showSheetCompletion:(id)showCompletion dismissSheetCompletion:(id)dismissCompletion {
    %orig;

    if (!DYYYIsCommentAudioReplaceEnabled()) {
        return;
    }

    AWECommentModel *comment = nil;
    if ([param respondsToSelector:@selector(selectdComment)]) {
        comment = [(AWECommentLongPressPanelParam *)param selectdComment];
    }

    if (!comment || !comment.audioModel) {
        return;
    }

    AWECommentModel *savedComment = comment;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (DYYYIsCommentAudioReplaceEnabled()) {
            [[AWECADownloadManager shared] showSaveDialogAndDownload:savedComment];
        }
    });
}

%end

// 4. 上传前再次替换
%hook AWECommentAudioUploadManager

- (void)startUploadAudioWithFilePath:(id)filePath {
    if (DYYYIsCommentAudioReplaceEnabled() && [filePath isKindOfClass:[NSString class]]) {
        NSString *path = (NSString *)filePath;
        if (![[AWECARecordEnhance shared] shouldSkipStickyReplaceForPath:path] &&
            [AWECAAudioReplacer shared].enabled &&
            [[NSFileManager defaultManager] fileExistsAtPath:path]) {
            [[AWECAAudioReplacer shared] replaceAudioAtPath:path];
        }
    }
    %orig;
}

- (void)uploadAudioWithFilePath:(id)filePath completion:(id)completion {
    if (DYYYIsCommentAudioReplaceEnabled() && [filePath isKindOfClass:[NSString class]]) {
        NSString *path = (NSString *)filePath;
        if (![[AWECARecordEnhance shared] shouldSkipStickyReplaceForPath:path] &&
            [AWECAAudioReplacer shared].enabled &&
            [[NSFileManager defaultManager] fileExistsAtPath:path]) {
            [[AWECAAudioReplacer shared] replaceAudioAtPath:path];
        }
    }
    %orig;
}

- (void)uploadAudioWithFilePath:(id)filePath authCompletion:(id)authCompletion completion:(id)completion {
    if (DYYYIsCommentAudioReplaceEnabled() && [filePath isKindOfClass:[NSString class]]) {
        NSString *path = (NSString *)filePath;
        if (![[AWECARecordEnhance shared] shouldSkipStickyReplaceForPath:path] &&
            [AWECAAudioReplacer shared].enabled &&
            [[NSFileManager defaultManager] fileExistsAtPath:path]) {
            [[AWECAAudioReplacer shared] replaceAudioAtPath:path];
        }
    }
    %orig;
}

%end

// 5. 预览气泡替换（Swift 类动态 Hook）
static void (*orig_dyyy_generateAudioPreviewBubble)(id self, SEL _cmd, id recordedModel);
static void hook_dyyy_generateAudioPreviewBubble(id self, SEL _cmd, id recordedModel) {
    if (!DYYYIsCommentAudioReplaceEnabled()) {
        if (orig_dyyy_generateAudioPreviewBubble) {
            orig_dyyy_generateAudioPreviewBubble(self, _cmd, recordedModel);
        }
        return;
    }

    NSString *audioPath = nil;
    @try {
        if (recordedModel && [recordedModel respondsToSelector:@selector(audioFilePath)]) {
            audioPath = [recordedModel valueForKey:@"audioFilePath"];
        }
    } @catch (__unused NSException *e) {
    }

    AWECARecordEnhance *enhance = [AWECARecordEnhance shared];

    if (recordedModel && [enhance shouldRunForCommentRecording] && audioPath.length) {
        [enhance waitForEnhancedPath:audioPath completion:^(BOOL ok, NSString *message) {
            if (ok) {
                double realDur = [AWECAUtils audioDurationAtPath:audioPath];
                @try {
                    [recordedModel setValue:@((long long)(realDur * 1000)) forKey:@"duration"];
                } @catch (__unused NSException *e) {
                }
            }
            if (orig_dyyy_generateAudioPreviewBubble) {
                orig_dyyy_generateAudioPreviewBubble(self, _cmd, recordedModel);
            }
            if (message.length) {
                [AWECAUtils showToast:message duration:2.5];
            }
        }];
        return;
    }

    if (recordedModel && ![enhance shouldSkipStickyReplaceForPath:audioPath] && [AWECAAudioReplacer shared].enabled) {
        if (audioPath.length > 0 && [[NSFileManager defaultManager] fileExistsAtPath:audioPath]) {
            BOOL ok = [[AWECAAudioReplacer shared] replaceAudioAtPath:audioPath];
            if (ok) {
                double realDur = [AWECAUtils audioDurationAtPath:audioPath];
                long long realMs = (long long)(realDur * 1000);
                @try {
                    [recordedModel setValue:@(realMs) forKey:@"duration"];
                } @catch (__unused NSException *e) {
                }
            }
        }
    }
    if (orig_dyyy_generateAudioPreviewBubble) {
        orig_dyyy_generateAudioPreviewBubble(self, _cmd, recordedModel);
    }
}

static void DYYYSetupCommentAudioInputElementHook(void) {
    Class cls = NSClassFromString(@"AWECommentInputViewSwiftImpl.CommentInputAudioInputElement")
                    ?: NSClassFromString(@"_TtC28AWECommentInputViewSwiftImpl29CommentInputAudioInputElement");
    if (!cls) {
        return;
    }
    SEL sel = @selector(generateAudioPreviewBubbleWithRecordedModel:);
    Method method = class_getInstanceMethod(cls, sel);
    if (method) {
        orig_dyyy_generateAudioPreviewBubble = (void (*)(id, SEL, id))method_getImplementation(method);
        method_setImplementation(method, (IMP)hook_dyyy_generateAudioPreviewBubble);
    }
}

// 6. 麦克风图标红点提示与录音触发（适配 41.7.0 handleAudioButtonTap / handleAudioButtonLongPress:）
static void (*orig_dyyy_audioIconViewDidLoad)(id self, SEL _cmd);
static void hook_dyyy_audioIconViewDidLoad(id self, SEL _cmd) {
    if (orig_dyyy_audioIconViewDidLoad) {
        orig_dyyy_audioIconViewDidLoad(self, _cmd);
    }

    UIView *elementView = nil;
    if ([self respondsToSelector:@selector(view)]) {
        elementView = [self performSelector:@selector(view)];
    }
    if (!elementView || [elementView viewWithTag:kAWECAStatusDotTag]) {
        return;
    }

    UIView *redDot = [[UIView alloc] initWithFrame:CGRectMake(elementView.bounds.size.width - 8, 2, 6, 6)];
    redDot.backgroundColor = [UIColor redColor];
    redDot.layer.cornerRadius = 3;
    redDot.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    redDot.hidden = ![AWECARecordEnhance shouldShowStatusDot];
    redDot.tag = kAWECAStatusDotTag;
    [elementView addSubview:redDot];
}

static void (*orig_dyyy_handleAudioButton)(id self, SEL _cmd);
static void hook_dyyy_handleAudioButton(id self, SEL _cmd) {
    if (DYYYIsCommentAudioReplaceEnabled()) {
        [[AWECARecordEnhance shared] armFromCommentButton];
    }
    if (orig_dyyy_handleAudioButton) {
        orig_dyyy_handleAudioButton(self, _cmd);
    }
}

static void (*orig_dyyy_handleAudioButtonTap)(id self, SEL _cmd);
static void hook_dyyy_handleAudioButtonTap(id self, SEL _cmd) {
    if (DYYYIsCommentAudioReplaceEnabled()) {
        [[AWECARecordEnhance shared] armFromCommentButton];
    }
    if (orig_dyyy_handleAudioButtonTap) {
        orig_dyyy_handleAudioButtonTap(self, _cmd);
    }
}

static void (*orig_dyyy_handleAudioButtonLongPress)(id self, SEL _cmd, id gesture);
static void hook_dyyy_handleAudioButtonLongPress(id self, SEL _cmd, id gesture) {
    if (DYYYIsCommentAudioReplaceEnabled()) {
        [[AWECARecordEnhance shared] armFromCommentButton];
    }
    if (orig_dyyy_handleAudioButtonLongPress) {
        orig_dyyy_handleAudioButtonLongPress(self, _cmd, gesture);
    }
}

static void DYYYSetupCommentAudioIconElementHook(void) {
    Class cls = NSClassFromString(@"AWECommentInputViewSwiftImpl.CommentAudioIconElement")
                    ?: NSClassFromString(@"_TtC28AWECommentInputViewSwiftImpl23CommentAudioIconElement");
    if (!cls) {
        return;
    }

    Method viewDidLoadMethod = class_getInstanceMethod(cls, @selector(viewDidLoad));
    if (viewDidLoadMethod) {
        orig_dyyy_audioIconViewDidLoad = (void (*)(id, SEL))method_getImplementation(viewDidLoadMethod);
        method_setImplementation(viewDidLoadMethod, (IMP)hook_dyyy_audioIconViewDidLoad);
    }

    Method legacyBtnMethod = class_getInstanceMethod(cls, NSSelectorFromString(@"handleAudioButton"));
    if (legacyBtnMethod) {
        orig_dyyy_handleAudioButton = (void (*)(id, SEL))method_getImplementation(legacyBtnMethod);
        method_setImplementation(legacyBtnMethod, (IMP)hook_dyyy_handleAudioButton);
    }

    Method tapBtnMethod = class_getInstanceMethod(cls, NSSelectorFromString(@"handleAudioButtonTap"));
    if (tapBtnMethod) {
        orig_dyyy_handleAudioButtonTap = (void (*)(id, SEL))method_getImplementation(tapBtnMethod);
        method_setImplementation(tapBtnMethod, (IMP)hook_dyyy_handleAudioButtonTap);
    }

    Method lpBtnMethod = class_getInstanceMethod(cls, NSSelectorFromString(@"handleAudioButtonLongPress:"));
    if (lpBtnMethod) {
        orig_dyyy_handleAudioButtonLongPress = (void (*)(id, SEL, id))method_getImplementation(lpBtnMethod);
        method_setImplementation(lpBtnMethod, (IMP)hook_dyyy_handleAudioButtonLongPress);
    }
}

%ctor {
    @autoreleasepool {
        [AWECAUtils ensureDirectoriesExist];
        [AWECAAudioReplacer shared];
        [AWECARecordEnhance shared];

        DYYYSetupCommentAudioInputElementHook();
        DYYYSetupCommentAudioIconElementHook();
        AWECASetupCommentHeaderButton();
    }
}
