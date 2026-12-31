#import "DYYYBatchUnfollowViewController.h"
#import "DYYYUtils.h"
#import <objc/message.h>
#import <objc/runtime.h>

#pragma mark - Global Active Session Hook Bridge

static BOOL gDYYYBatchUnfollowActive = NO;
static __weak DYYYBatchUnfollowViewController *gDYYYActiveBatchUnfollowVC = nil;

BOOL DYYYBatchUnfollowIsActive(void) {
    return gDYYYBatchUnfollowActive && gDYYYActiveBatchUnfollowVC != nil;
}

BOOL DYYYIsBatchCleanFollowEnabled(void) {
    id val = [[NSUserDefaults standardUserDefaults] objectForKey:@"DYYYEnableBatchCleanFollow"];
    if (val == nil) {
        return YES; // 默认开启，安装即可在「我的关注」红框位置使用
    }
    return [val boolValue];
}

#pragma mark - Safe KVC / Selector Helpers

static id DYYYSafeObj(id obj, SEL sel) {
    if (!obj || ![obj respondsToSelector:sel]) {
        return nil;
    }
    @try {
        return ((id (*)(id, SEL))objc_msgSend)(obj, sel);
    } @catch (__unused NSException *e) {
        return nil;
    }
}

static BOOL DYYYSafeBool(id obj, SEL sel) {
    if (!obj || ![obj respondsToSelector:sel]) {
        return NO;
    }
    @try {
        return ((BOOL (*)(id, SEL))objc_msgSend)(obj, sel);
    } @catch (__unused NSException *e) {
        return NO;
    }
}

static long long DYYYSafeLongLong(id obj, SEL sel) {
    if (!obj || ![obj respondsToSelector:sel]) {
        return 0;
    }
    @try {
        return ((long long (*)(id, SEL))objc_msgSend)(obj, sel);
    } @catch (__unused NSException *e) {
        return 0;
    }
}

static NSString *DYYYNonEmptyString(id val) {
    if ([val isKindOfClass:[NSString class]]) {
        NSString *s = (NSString *)val;
        return s.length > 0 ? s : nil;
    }
    if ([val isKindOfClass:[NSNumber class]]) {
        return [(NSNumber *)val stringValue];
    }
    return nil;
}

#pragma mark - Internal User Item Model

typedef NS_ENUM(NSInteger, DYYYBatchFilterMode) {
    DYYYBatchFilterModeAll = 0,
    DYYYBatchFilterModeOneWay,        // 单向关注（对方未回关）
    DYYYBatchFilterModeMutual,        // 已互关
    DYYYBatchFilterModeSpecial,       // 特别关注
    DYYYBatchFilterModeInvalid,       // 无效/已注销账号
};

@interface DYYYBatchFollowItem : NSObject
@property (nonatomic, strong) id cellViewModel; // AWERelationListCellBaseViewModel
@property (nonatomic, copy) NSString *userID;
@property (nonatomic, copy) NSString *displayName;
@property (nonatomic, copy) NSString *nickname;
@property (nonatomic, copy) NSString *alias;
@property (nonatomic, copy) NSString *subtitle;
@property (nonatomic, copy, nullable) NSString *avatarURL;
@property (nonatomic, assign) BOOL isMutual;
@property (nonatomic, assign) BOOL isSpecial;
@property (nonatomic, assign) BOOL isTop;
@property (nonatomic, assign) BOOL isInvalid;
@property (nonatomic, assign) BOOL isUnfollowed;
@end

@implementation DYYYBatchFollowItem
@end

#pragma mark - Avatar Cache

static NSCache<NSString *, UIImage *> *DYYYBatchAvatarCache(void) {
    static NSCache<NSString *, UIImage *> *cache = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        cache = [[NSCache alloc] init];
        cache.countLimit = 240;
    });
    return cache;
}

#pragma mark - User Table Cell

@interface DYYYBatchFollowUserCell : UITableViewCell
@property (nonatomic, strong) UIImageView *checkIconView;
@property (nonatomic, strong) UIImageView *avatarView;
@property (nonatomic, strong) UILabel *nameLabel;
@property (nonatomic, strong) UIStackView *tagStackView;
@property (nonatomic, strong) UILabel *subtitleLabel;
@property (nonatomic, copy, nullable) NSString *currentAvatarURL;
- (void)configureWithItem:(DYYYBatchFollowItem *)item selected:(BOOL)isSelected protectedHint:(BOOL)isProtected;
@end

@implementation DYYYBatchFollowUserCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self) {
        self.selectionStyle = UITableViewCellSelectionStyleNone;
        self.backgroundColor = [UIColor clearColor];
        self.contentView.backgroundColor = [UIColor clearColor];

        _checkIconView = [[UIImageView alloc] init];
        _checkIconView.contentMode = UIViewContentModeScaleAspectFit;
        _checkIconView.translatesAutoresizingMaskIntoConstraints = NO;
        [self.contentView addSubview:_checkIconView];

        _avatarView = [[UIImageView alloc] init];
        _avatarView.contentMode = UIViewContentModeScaleAspectFill;
        _avatarView.clipsToBounds = YES;
        _avatarView.layer.cornerRadius = 22.0;
        _avatarView.backgroundColor = [UIColor tertiarySystemFillColor];
        _avatarView.translatesAutoresizingMaskIntoConstraints = NO;
        [self.contentView addSubview:_avatarView];

        _nameLabel = [[UILabel alloc] init];
        _nameLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightMedium];
        _nameLabel.textColor = [UIColor labelColor];
        _nameLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        _nameLabel.translatesAutoresizingMaskIntoConstraints = NO;

        _tagStackView = [[UIStackView alloc] init];
        _tagStackView.axis = UILayoutConstraintAxisHorizontal;
        _tagStackView.spacing = 4.0;
        _tagStackView.alignment = UIStackViewAlignmentCenter;
        _tagStackView.translatesAutoresizingMaskIntoConstraints = NO;
        [_tagStackView setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [_tagStackView setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

        UIStackView *topRow = [[UIStackView alloc] initWithArrangedSubviews:@[_nameLabel, _tagStackView]];
        topRow.axis = UILayoutConstraintAxisHorizontal;
        topRow.spacing = 6.0;
        topRow.alignment = UIStackViewAlignmentCenter;
        topRow.translatesAutoresizingMaskIntoConstraints = NO;

        _subtitleLabel = [[UILabel alloc] init];
        _subtitleLabel.font = [UIFont systemFontOfSize:12.0];
        _subtitleLabel.textColor = [UIColor secondaryLabelColor];
        _subtitleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        _subtitleLabel.translatesAutoresizingMaskIntoConstraints = NO;

        UIStackView *textStack = [[UIStackView alloc] initWithArrangedSubviews:@[topRow, _subtitleLabel]];
        textStack.axis = UILayoutConstraintAxisVertical;
        textStack.spacing = 3.0;
        textStack.alignment = UIStackViewAlignmentLeading;
        textStack.translatesAutoresizingMaskIntoConstraints = NO;
        [self.contentView addSubview:textStack];

        [NSLayoutConstraint activateConstraints:@[
            [_checkIconView.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:16.0],
            [_checkIconView.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],
            [_checkIconView.widthAnchor constraintEqualToConstant:22.0],
            [_checkIconView.heightAnchor constraintEqualToConstant:22.0],

            [_avatarView.leadingAnchor constraintEqualToAnchor:_checkIconView.trailingAnchor constant:12.0],
            [_avatarView.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],
            [_avatarView.widthAnchor constraintEqualToConstant:44.0],
            [_avatarView.heightAnchor constraintEqualToConstant:44.0],

            [textStack.leadingAnchor constraintEqualToAnchor:_avatarView.trailingAnchor constant:12.0],
            [textStack.trailingAnchor constraintLessThanOrEqualToAnchor:self.contentView.trailingAnchor constant:-16.0],
            [textStack.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],
        ]];
    }
    return self;
}

- (UILabel *)makeTagLabel:(NSString *)text textColor:(UIColor *)textColor bgColor:(UIColor *)bgColor {
    UILabel *label = [[UILabel alloc] init];
    label.text = [NSString stringWithFormat:@" %@ ", text];
    label.font = [UIFont systemFontOfSize:10.5 weight:UIFontWeightMedium];
    label.textColor = textColor;
    label.backgroundColor = bgColor;
    label.layer.cornerRadius = 4.0;
    label.clipsToBounds = YES;
    return label;
}

- (void)configureWithItem:(DYYYBatchFollowItem *)item selected:(BOOL)isSelected protectedHint:(BOOL)isProtected {
    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:20.0 weight:UIImageSymbolWeightRegular];
    if (isSelected) {
        self.checkIconView.image = [UIImage systemImageNamed:@"checkmark.circle.fill" withConfiguration:cfg];
        self.checkIconView.tintColor = [UIColor colorWithRed:0.996 green:0.173 blue:0.333 alpha:1.0];
    } else {
        self.checkIconView.image = [UIImage systemImageNamed:@"circle" withConfiguration:cfg];
        self.checkIconView.tintColor = isProtected ? [UIColor quaternaryLabelColor] : [UIColor tertiaryLabelColor];
    }

    self.nameLabel.text = item.displayName.length > 0 ? item.displayName : @"未知用户";

    for (UIView *v in [self.tagStackView.arrangedSubviews copy]) {
        [self.tagStackView removeArrangedSubview:v];
        [v removeFromSuperview];
    }
    if (item.isSpecial) {
        [self.tagStackView addArrangedSubview:[self makeTagLabel:@"特别关注"
                                                       textColor:[UIColor colorWithRed:0.88 green:0.52 blue:0.08 alpha:1.0]
                                                         bgColor:[UIColor colorWithRed:1.0 green:0.65 blue:0.12 alpha:0.14]]];
    }
    if (item.isMutual) {
        [self.tagStackView addArrangedSubview:[self makeTagLabel:@"互关"
                                                       textColor:[UIColor colorWithRed:0.15 green:0.55 blue:0.95 alpha:1.0]
                                                         bgColor:[UIColor colorWithRed:0.15 green:0.55 blue:0.95 alpha:0.12]]];
    }
    if (item.isTop) {
        [self.tagStackView addArrangedSubview:[self makeTagLabel:@"置顶"
                                                       textColor:[UIColor colorWithRed:0.55 green:0.35 blue:0.95 alpha:1.0]
                                                         bgColor:[UIColor colorWithRed:0.55 green:0.35 blue:0.95 alpha:0.12]]];
    }
    if (item.isInvalid) {
        [self.tagStackView addArrangedSubview:[self makeTagLabel:@"已注销"
                                                       textColor:[UIColor secondaryLabelColor]
                                                         bgColor:[UIColor tertiarySystemFillColor]]];
    }

    NSMutableString *sub = [NSMutableString string];
    if (item.alias.length > 0 && item.nickname.length > 0 && ![item.alias isEqualToString:item.nickname]) {
        [sub appendFormat:@"昵称：%@", item.nickname];
    }
    if (item.subtitle.length > 0) {
        if (sub.length > 0) [sub appendString:@" · "];
        [sub appendString:item.subtitle];
    }
    if (sub.length == 0) {
        [sub appendString:item.isMutual ? @"互相关注" : @"单向关注"];
    }
    self.subtitleLabel.text = sub;
    self.contentView.alpha = (isProtected && !isSelected) ? 0.65 : 1.0;

    // 异步加载头像
    self.currentAvatarURL = item.avatarURL;
    if (item.avatarURL.length == 0) {
        self.avatarView.image = [UIImage systemImageNamed:@"person.crop.circle.fill"];
        self.avatarView.tintColor = [UIColor tertiaryLabelColor];
        return;
    }

    UIImage *cached = [DYYYBatchAvatarCache() objectForKey:item.avatarURL];
    if (cached) {
        self.avatarView.image = cached;
        return;
    }

    self.avatarView.image = nil;
    NSURL *url = [NSURL URLWithString:item.avatarURL];
    if (!url) return;
    NSString *requestedURL = [item.avatarURL copy];
    __weak typeof(self) weakSelf = self;
    [[[NSURLSession sharedSession] dataTaskWithURL:url completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        if (!data || error) return;
        UIImage *img = [UIImage imageWithData:data];
        if (!img) return;
        [DYYYBatchAvatarCache() setObject:img forKey:requestedURL];
        dispatch_async(dispatch_get_main_queue(), ^{
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (strongSelf && [strongSelf.currentAvatarURL isEqualToString:requestedURL]) {
                strongSelf.avatarView.image = img;
            }
        });
    }] resume];
}

@end

#pragma mark - DYYYBatchUnfollowViewController

@interface DYYYBatchUnfollowViewController () <UITableViewDataSource, UITableViewDelegate, UISearchBarDelegate>
@property (nonatomic, weak) id userListViewModel; // AWEFollowListUserListViewModel
@property (nonatomic, weak) id followListVC;      // AWEFollowListViewController

@property (nonatomic, strong) NSMutableArray<DYYYBatchFollowItem *> *allItems;
@property (nonatomic, strong) NSMutableArray<DYYYBatchFollowItem *> *filteredItems;
@property (nonatomic, strong) NSMutableSet<NSString *> *selectedUserIDs;
@property (nonatomic, strong) NSMutableSet<NSString *> *unfollowedUserIDs;

@property (nonatomic, assign) DYYYBatchFilterMode filterMode;
@property (nonatomic, copy) NSString *searchKeyword;
@property (nonatomic, assign) BOOL protectMutual;
@property (nonatomic, assign) BOOL protectSpecial;
@property (nonatomic, assign) BOOL protectTop;

// UI
@property (nonatomic, strong) UILabel *navSubtitleLabel;
@property (nonatomic, strong) UIBarButtonItem *loadAllBarButton;
@property (nonatomic, strong) UISearchBar *searchBar;
@property (nonatomic, strong) NSArray<UIButton *> *filterButtons;
@property (nonatomic, strong) UIButton *protectMutualBtn;
@property (nonatomic, strong) UIButton *protectSpecialBtn;
@property (nonatomic, strong) UIButton *protectTopBtn;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UIButton *footerLoadMoreButton;
@property (nonatomic, strong) UILabel *emptyStateLabel;
@property (nonatomic, strong) UIButton *selectAllButton;
@property (nonatomic, strong) UIButton *invertButton;
@property (nonatomic, strong) UIButton *unfollowButton;

// Load-all pagination state
@property (nonatomic, assign) BOOL isAutoLoadingAll;
@property (nonatomic, strong, nullable) NSTimer *loadPollTimer;
@property (nonatomic, assign) NSInteger loadStallTicks;
@property (nonatomic, assign) NSInteger lastLoadedRawCount;

// Batch execution state
@property (nonatomic, assign) BOOL isExecuting;
@property (nonatomic, assign) BOOL stopRequested;
@property (nonatomic, strong) NSMutableArray<DYYYBatchFollowItem *> *executionQueue;
@property (nonatomic, assign) NSInteger executionIndex;
@property (nonatomic, assign) NSInteger successCount;
@property (nonatomic, assign) NSInteger failCount;
@property (nonatomic, assign) NSInteger consecutiveErrorCount;
@property (nonatomic, copy, nullable) NSString *currentTargetUID;
@property (nonatomic, assign) NSUInteger currentStepToken;

// Progress overlay
@property (nonatomic, strong, nullable) UIView *progressOverlay;
@property (nonatomic, strong, nullable) UILabel *progressTitleLabel;
@property (nonatomic, strong, nullable) UILabel *progressDetailLabel;
@property (nonatomic, strong, nullable) UIProgressView *progressBar;
@property (nonatomic, strong, nullable) UIButton *progressStopButton;

- (void)handleUnfollowCallbackForUser:(id _Nullable)user status:(long long)status error:(NSError *_Nullable)error;
@end

void DYYYBatchUnfollowNotifyResult(id _Nullable user, long long status, NSError *_Nullable error) {
    DYYYBatchUnfollowViewController *vc = gDYYYActiveBatchUnfollowVC;
    if (!gDYYYBatchUnfollowActive || !vc) {
        return;
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        [vc handleUnfollowCallbackForUser:user status:status error:error];
    });
}

@implementation DYYYBatchUnfollowViewController

+ (void)presentFromViewController:(UIViewController *)hostVC
                userListViewModel:(id)userListViewModel
                     followListVC:(id _Nullable)followListVC {
    if (!hostVC || !userListViewModel) {
        [DYYYUtils showToast:@"未获取到当前关注列表，请稍后重试"];
        return;
    }
    DYYYBatchUnfollowViewController *vc = [[DYYYBatchUnfollowViewController alloc] init];
    vc.userListViewModel = userListViewModel;
    vc.followListVC = followListVC;

    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    nav.modalPresentationStyle = UIModalPresentationPageSheet;
    if (@available(iOS 15.0, *)) {
        UISheetPresentationController *sheet = nav.sheetPresentationController;
        if (sheet) {
            sheet.detents = @[UISheetPresentationControllerDetent.largeDetent];
            sheet.prefersGrabberVisible = YES;
        }
    }
    [hostVC presentViewController:nav animated:YES completion:nil];
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _allItems = [NSMutableArray array];
        _filteredItems = [NSMutableArray array];
        _selectedUserIDs = [NSMutableSet set];
        _unfollowedUserIDs = [NSMutableSet set];
        _filterMode = DYYYBatchFilterModeAll;
        _searchKeyword = @"";
        _protectMutual = YES;
        _protectSpecial = YES;
        _protectTop = YES;
    }
    return self;
}

- (void)dealloc {
    [self stopAutoLoadingAll];
    if (gDYYYActiveBatchUnfollowVC == self) {
        gDYYYBatchUnfollowActive = NO;
        gDYYYActiveBatchUnfollowVC = nil;
    }
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor systemBackgroundColor];

    [self setupNavBar];
    [self setupTopControls];
    [self setupTableView];
    [self setupBottomBar];

    [self syncModelsFromViewModel];
    [self applyFiltersAndReload];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self stopAutoLoadingAll];
    if (self.isExecuting) {
        self.stopRequested = YES;
        gDYYYBatchUnfollowActive = NO;
    }
}

#pragma mark - UI Setup

- (void)setupNavBar {
    UIView *titleBox = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 200, 38)];
    UILabel *titleLabel = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 200, 20)];
    titleLabel.text = @"批量清理关注";
    titleLabel.font = [UIFont systemFontOfSize:16.0 weight:UIFontWeightSemibold];
    titleLabel.textColor = [UIColor labelColor];
    titleLabel.textAlignment = NSTextAlignmentCenter;

    self.navSubtitleLabel = [[UILabel alloc] initWithFrame:CGRectMake(0, 21, 200, 15)];
    self.navSubtitleLabel.font = [UIFont systemFontOfSize:11.5];
    self.navSubtitleLabel.textColor = [UIColor secondaryLabelColor];
    self.navSubtitleLabel.textAlignment = NSTextAlignmentCenter;

    [titleBox addSubview:titleLabel];
    [titleBox addSubview:self.navSubtitleLabel];
    self.navigationItem.titleView = titleBox;

    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"关闭"
                                                                             style:UIBarButtonItemStylePlain
                                                                            target:self
                                                                            action:@selector(closeTapped)];
    self.loadAllBarButton = [[UIBarButtonItem alloc] initWithTitle:@"加载全部"
                                                             style:UIBarButtonItemStylePlain
                                                            target:self
                                                            action:@selector(toggleLoadAllTapped)];
    self.loadAllBarButton.tintColor = [UIColor colorWithRed:0.996 green:0.173 blue:0.333 alpha:1.0];
    self.navigationItem.rightBarButtonItem = self.loadAllBarButton;
}

- (UIButton *)makeFilterChipWithTitle:(NSString *)title tag:(NSInteger)tag {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
    btn.tag = tag;
    [btn setTitle:title forState:UIControlStateNormal];
    btn.titleLabel.font = [UIFont systemFontOfSize:12.5 weight:UIFontWeightMedium];
    btn.layer.cornerRadius = 6.0;
    btn.contentEdgeInsets = UIEdgeInsetsMake(5, 11, 5, 11);
    [btn addTarget:self action:@selector(filterChipTapped:) forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

- (UIButton *)makeProtectChipWithTitle:(NSString *)title action:(SEL)action {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
    [btn setTitle:title forState:UIControlStateNormal];
    btn.titleLabel.font = [UIFont systemFontOfSize:11.5 weight:UIFontWeightMedium];
    btn.layer.cornerRadius = 11.0;
    btn.contentEdgeInsets = UIEdgeInsetsMake(4, 9, 4, 9);
    [btn addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

- (void)setupTopControls {
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;

    self.searchBar = [[UISearchBar alloc] init];
    self.searchBar.placeholder = @"搜索昵称、备注或抖音 UID";
    self.searchBar.searchBarStyle = UISearchBarStyleMinimal;
    self.searchBar.delegate = self;
    self.searchBar.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.searchBar];

    // Filter chips row
    UIScrollView *chipScroll = [[UIScrollView alloc] init];
    chipScroll.showsHorizontalScrollIndicator = NO;
    chipScroll.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:chipScroll];

    UIStackView *chipStack = [[UIStackView alloc] init];
    chipStack.axis = UILayoutConstraintAxisHorizontal;
    chipStack.spacing = 8.0;
    chipStack.translatesAutoresizingMaskIntoConstraints = NO;
    [chipScroll addSubview:chipStack];

    NSArray<NSString *> *titles = @[@"全部", @"单向关注", @"已互关", @"特别关注", @"无效账号"];
    NSMutableArray<UIButton *> *btns = [NSMutableArray array];
    for (NSInteger i = 0; i < (NSInteger)titles.count; i++) {
        UIButton *b = [self makeFilterChipWithTitle:titles[i] tag:i];
        [chipStack addArrangedSubview:b];
        [btns addObject:b];
    }
    self.filterButtons = btns;

    // Protection strip
    UIView *protectBar = [[UIView alloc] init];
    protectBar.backgroundColor = [UIColor secondarySystemBackgroundColor];
    protectBar.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:protectBar];

    UILabel *protectLabel = [[UILabel alloc] init];
    protectLabel.text = @"全选保护：";
    protectLabel.font = [UIFont systemFontOfSize:11.5 weight:UIFontWeightMedium];
    protectLabel.textColor = [UIColor secondaryLabelColor];
    protectLabel.translatesAutoresizingMaskIntoConstraints = NO;

    self.protectMutualBtn = [self makeProtectChipWithTitle:@"互关" action:@selector(toggleProtectMutual)];
    self.protectSpecialBtn = [self makeProtectChipWithTitle:@"特别关注" action:@selector(toggleProtectSpecial)];
    self.protectTopBtn = [self makeProtectChipWithTitle:@"置顶" action:@selector(toggleProtectTop)];

    UIStackView *protectStack = [[UIStackView alloc] initWithArrangedSubviews:@[
        protectLabel, self.protectMutualBtn, self.protectSpecialBtn, self.protectTopBtn
    ]];
    protectStack.axis = UILayoutConstraintAxisHorizontal;
    protectStack.spacing = 6.0;
    protectStack.alignment = UIStackViewAlignmentCenter;
    protectStack.translatesAutoresizingMaskIntoConstraints = NO;
    [protectBar addSubview:protectStack];

    UIView *sep = [[UIView alloc] init];
    sep.backgroundColor = [UIColor separatorColor];
    sep.translatesAutoresizingMaskIntoConstraints = NO;
    [protectBar addSubview:sep];

    [NSLayoutConstraint activateConstraints:@[
        [self.searchBar.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [self.searchBar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:8.0],
        [self.searchBar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-8.0],
        [self.searchBar.heightAnchor constraintEqualToConstant:46.0],

        [chipScroll.topAnchor constraintEqualToAnchor:self.searchBar.bottomAnchor constant:2.0],
        [chipScroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [chipScroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [chipScroll.heightAnchor constraintEqualToConstant:34.0],

        [chipStack.leadingAnchor constraintEqualToAnchor:chipScroll.contentLayoutGuide.leadingAnchor constant:16.0],
        [chipStack.trailingAnchor constraintEqualToAnchor:chipScroll.contentLayoutGuide.trailingAnchor constant:-16.0],
        [chipStack.centerYAnchor constraintEqualToAnchor:chipScroll.frameLayoutGuide.centerYAnchor],

        [protectBar.topAnchor constraintEqualToAnchor:chipScroll.bottomAnchor constant:6.0],
        [protectBar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [protectBar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [protectBar.heightAnchor constraintEqualToConstant:38.0],

        [protectStack.leadingAnchor constraintEqualToAnchor:protectBar.leadingAnchor constant:16.0],
        [protectStack.centerYAnchor constraintEqualToAnchor:protectBar.centerYAnchor],

        [sep.leadingAnchor constraintEqualToAnchor:protectBar.leadingAnchor],
        [sep.trailingAnchor constraintEqualToAnchor:protectBar.trailingAnchor],
        [sep.bottomAnchor constraintEqualToAnchor:protectBar.bottomAnchor],
        [sep.heightAnchor constraintEqualToConstant:0.5],
    ]];

    protectBar.tag = 9101;
    [self updateChipStyles];
    [self updateProtectStyles];
}

- (void)setupTableView {
    UIView *protectBar = [self.view viewWithTag:9101];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.rowHeight = 66.0;
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    self.tableView.separatorInset = UIEdgeInsetsMake(0, 102, 0, 16);
    self.tableView.backgroundColor = [UIColor systemBackgroundColor];
    [self.tableView registerClass:[DYYYBatchFollowUserCell class] forCellReuseIdentifier:@"DYYYBatchFollowUserCell"];
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.tableView];

    UIView *footer = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 56)];
    self.footerLoadMoreButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.footerLoadMoreButton.frame = CGRectMake(16, 8, 288, 38);
    self.footerLoadMoreButton.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    self.footerLoadMoreButton.titleLabel.font = [UIFont systemFontOfSize:13.5 weight:UIFontWeightMedium];
    self.footerLoadMoreButton.layer.cornerRadius = 8.0;
    self.footerLoadMoreButton.backgroundColor = [UIColor secondarySystemBackgroundColor];
    [self.footerLoadMoreButton setTitleColor:[UIColor secondaryLabelColor] forState:UIControlStateNormal];
    [self.footerLoadMoreButton addTarget:self action:@selector(loadMoreOnceTapped) forControlEvents:UIControlEventTouchUpInside];
    [footer addSubview:self.footerLoadMoreButton];
    self.tableView.tableFooterView = footer;

    self.emptyStateLabel = [[UILabel alloc] init];
    self.emptyStateLabel.text = @"当前筛选条件下暂无关注用户";
    self.emptyStateLabel.font = [UIFont systemFontOfSize:14.0];
    self.emptyStateLabel.textColor = [UIColor secondaryLabelColor];
    self.emptyStateLabel.textAlignment = NSTextAlignmentCenter;
    self.emptyStateLabel.hidden = YES;
    self.emptyStateLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.emptyStateLabel];

    [NSLayoutConstraint activateConstraints:@[
        [self.tableView.topAnchor constraintEqualToAnchor:protectBar.bottomAnchor],
        [self.tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],

        [self.emptyStateLabel.centerXAnchor constraintEqualToAnchor:self.tableView.centerXAnchor],
        [self.emptyStateLabel.centerYAnchor constraintEqualToAnchor:self.tableView.centerYAnchor constant:-20.0],
    ]];
}

- (void)setupBottomBar {
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;

    UIView *bottomBar = [[UIView alloc] init];
    bottomBar.backgroundColor = [UIColor secondarySystemBackgroundColor];
    bottomBar.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:bottomBar];

    UIView *topLine = [[UIView alloc] init];
    topLine.backgroundColor = [UIColor separatorColor];
    topLine.translatesAutoresizingMaskIntoConstraints = NO;
    [bottomBar addSubview:topLine];

    self.selectAllButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.selectAllButton setTitle:@"全选当前" forState:UIControlStateNormal];
    [self.selectAllButton setTitleColor:[UIColor labelColor] forState:UIControlStateNormal];
    self.selectAllButton.titleLabel.font = [UIFont systemFontOfSize:14.0 weight:UIFontWeightMedium];
    [self.selectAllButton addTarget:self action:@selector(selectAllCurrentTapped) forControlEvents:UIControlEventTouchUpInside];
    self.selectAllButton.translatesAutoresizingMaskIntoConstraints = NO;
    [bottomBar addSubview:self.selectAllButton];

    self.invertButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.invertButton setTitle:@"反选" forState:UIControlStateNormal];
    [self.invertButton setTitleColor:[UIColor secondaryLabelColor] forState:UIControlStateNormal];
    self.invertButton.titleLabel.font = [UIFont systemFontOfSize:13.5 weight:UIFontWeightRegular];
    [self.invertButton addTarget:self action:@selector(invertSelectionTapped) forControlEvents:UIControlEventTouchUpInside];
    self.invertButton.translatesAutoresizingMaskIntoConstraints = NO;
    [bottomBar addSubview:self.invertButton];

    self.unfollowButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.unfollowButton setTitle:@"取消关注 (0)" forState:UIControlStateNormal];
    [self.unfollowButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    self.unfollowButton.titleLabel.font = [UIFont systemFontOfSize:14.5 weight:UIFontWeightSemibold];
    self.unfollowButton.backgroundColor = [UIColor colorWithRed:0.996 green:0.173 blue:0.333 alpha:1.0];
    self.unfollowButton.layer.cornerRadius = 20.0;
    self.unfollowButton.contentEdgeInsets = UIEdgeInsetsMake(0, 20, 0, 20);
    [self.unfollowButton addTarget:self action:@selector(startBatchUnfollowTapped) forControlEvents:UIControlEventTouchUpInside];
    self.unfollowButton.translatesAutoresizingMaskIntoConstraints = NO;
    [bottomBar addSubview:self.unfollowButton];

    [NSLayoutConstraint activateConstraints:@[
        [self.tableView.bottomAnchor constraintEqualToAnchor:bottomBar.topAnchor],

        [bottomBar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [bottomBar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [bottomBar.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [bottomBar.topAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-64.0],

        [topLine.topAnchor constraintEqualToAnchor:bottomBar.topAnchor],
        [topLine.leadingAnchor constraintEqualToAnchor:bottomBar.leadingAnchor],
        [topLine.trailingAnchor constraintEqualToAnchor:bottomBar.trailingAnchor],
        [topLine.heightAnchor constraintEqualToConstant:0.5],

        [self.selectAllButton.leadingAnchor constraintEqualToAnchor:bottomBar.leadingAnchor constant:16.0],
        [self.selectAllButton.topAnchor constraintEqualToAnchor:bottomBar.topAnchor constant:14.0],
        [self.selectAllButton.heightAnchor constraintEqualToConstant:36.0],

        [self.invertButton.leadingAnchor constraintEqualToAnchor:self.selectAllButton.trailingAnchor constant:14.0],
        [self.invertButton.centerYAnchor constraintEqualToAnchor:self.selectAllButton.centerYAnchor],
        [self.invertButton.heightAnchor constraintEqualToConstant:36.0],

        [self.unfollowButton.trailingAnchor constraintEqualToAnchor:bottomBar.trailingAnchor constant:-16.0],
        [self.unfollowButton.centerYAnchor constraintEqualToAnchor:self.selectAllButton.centerYAnchor],
        [self.unfollowButton.heightAnchor constraintEqualToConstant:40.0],
        [self.unfollowButton.widthAnchor constraintGreaterThanOrEqualToConstant:132.0],
    ]];
}

#pragma mark - Data Extraction from AWEFollowListUserListViewModel

- (BOOL)vmHasMore {
    id vm = self.userListViewModel;
    if (!vm) return NO;
    if (DYYYSafeBool(vm, NSSelectorFromString(@"hasMore"))) {
        return YES;
    }
    id dc = DYYYSafeObj(vm, NSSelectorFromString(@"dataController"));
    if (dc && DYYYSafeBool(dc, NSSelectorFromString(@"hasMore"))) {
        return YES;
    }
    return NO;
}

- (BOOL)vmIsRequestOnAir {
    id vm = self.userListViewModel;
    if (!vm) return NO;
    if (DYYYSafeBool(vm, NSSelectorFromString(@"isRequestOnAir"))) {
        return YES;
    }
    id dc = DYYYSafeObj(vm, NSSelectorFromString(@"dataController"));
    if (dc && DYYYSafeBool(dc, NSSelectorFromString(@"isRequestOnAir"))) {
        return YES;
    }
    return NO;
}

- (void)syncModelsFromViewModel {
    id vm = self.userListViewModel;
    if (!vm) return;

    NSArray *models = DYYYSafeObj(vm, NSSelectorFromString(@"modelsArray"));
    if (![models isKindOfClass:[NSArray class]]) {
        return;
    }

    NSMutableArray<DYYYBatchFollowItem *> *items = [NSMutableArray arrayWithCapacity:models.count];
    NSMutableSet<NSString *> *seenUIDs = [NSMutableSet setWithCapacity:models.count];

    for (id cellVM in models) {
        if (!cellVM) continue;

        // 跳过已取消关注的用户
        BOOL alreadyUnfollowed = DYYYSafeBool(cellVM, NSSelectorFromString(@"isUnFollowed"));
        NSString *uid = DYYYNonEmptyString(DYYYSafeObj(cellVM, NSSelectorFromString(@"userID")));
        if (!uid) {
            id userModel = DYYYSafeObj(cellVM, NSSelectorFromString(@"getUserModel"));
            uid = DYYYNonEmptyString(DYYYSafeObj(userModel, NSSelectorFromString(@"userID")));
        }
        if (uid.length == 0 || [seenUIDs containsObject:uid] || [self.unfollowedUserIDs containsObject:uid]) {
            continue;
        }
        if (alreadyUnfollowed) {
            continue;
        }
        BOOL isInvalid = DYYYSafeBool(cellVM, NSSelectorFromString(@"isInvalidAccount"))
            || DYYYSafeBool(cellVM, NSSelectorFromString(@"isInValidAccount"));
        long long followStatus = DYYYSafeLongLong(cellVM, NSSelectorFromString(@"followStatus"));
        if (!isInvalid && followStatus == 0) {
            // 进一步检查底层 userModel
            id userModel = DYYYSafeObj(cellVM, NSSelectorFromString(@"getUserModel"));
            long long uStatus = DYYYSafeLongLong(userModel, NSSelectorFromString(@"followStatus"));
            if (uStatus == 0) {
                continue;
            }
            followStatus = uStatus;
        }

        [seenUIDs addObject:uid];

        DYYYBatchFollowItem *item = [[DYYYBatchFollowItem alloc] init];
        item.cellViewModel = cellVM;
        item.userID = uid;
        item.displayName = DYYYNonEmptyString(DYYYSafeObj(cellVM, NSSelectorFromString(@"displayName")))
            ?: DYYYNonEmptyString(DYYYSafeObj(cellVM, NSSelectorFromString(@"nickname")))
            ?: @"未知用户";
        item.nickname = DYYYNonEmptyString(DYYYSafeObj(cellVM, NSSelectorFromString(@"nickname"))) ?: @"";
        item.alias = DYYYNonEmptyString(DYYYSafeObj(cellVM, NSSelectorFromString(@"alias"))) ?: @"";
        item.subtitle = DYYYNonEmptyString(DYYYSafeObj(cellVM, NSSelectorFromString(@"desText"))) ?: @"";

        long long followerStatus = DYYYSafeLongLong(cellVM, NSSelectorFromString(@"followerStatus"));
        BOOL isFriend = DYYYSafeBool(cellVM, NSSelectorFromString(@"isFriend"));
        item.isMutual = (isFriend || followStatus == 2 || followerStatus == 1);
        item.isSpecial = DYYYSafeBool(cellVM, NSSelectorFromString(@"isSpecialFollow"));
        item.isTop = DYYYSafeBool(cellVM, NSSelectorFromString(@"isTop"));
        item.isInvalid = isInvalid;

        // 头像 URL
        NSArray *avatarURLs = DYYYSafeObj(cellVM, NSSelectorFromString(@"avatarURLs"));
        if ([avatarURLs isKindOfClass:[NSArray class]] && avatarURLs.count > 0) {
            id first = avatarURLs.firstObject;
            if ([first isKindOfClass:[NSString class]]) {
                item.avatarURL = first;
            } else if ([first isKindOfClass:[NSURL class]]) {
                item.avatarURL = [(NSURL *)first absoluteString];
            }
        }
        if (item.avatarURL.length == 0) {
            id adapter = DYYYSafeObj(cellVM, NSSelectorFromString(@"adapterModel"));
            NSArray *thumbURLs = DYYYSafeObj(adapter, NSSelectorFromString(@"avatar168FromThumbnailURLs"));
            if ([thumbURLs isKindOfClass:[NSArray class]] && thumbURLs.count > 0 && [thumbURLs.firstObject isKindOfClass:[NSString class]]) {
                item.avatarURL = thumbURLs.firstObject;
            }
        }

        [items addObject:item];
    }

    self.allItems = items;
}

#pragma mark - Filtering & Selection Logic

- (BOOL)isItemProtected:(DYYYBatchFollowItem *)item {
    if (self.protectMutual && item.isMutual) return YES;
    if (self.protectSpecial && item.isSpecial) return YES;
    if (self.protectTop && item.isTop) return YES;
    return NO;
}

- (void)applyFiltersAndReload {
    NSString *kw = [self.searchKeyword stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]].lowercaseString;
    NSMutableArray<DYYYBatchFollowItem *> *result = [NSMutableArray array];

    for (DYYYBatchFollowItem *item in self.allItems) {
        if (item.isUnfollowed || [self.unfollowedUserIDs containsObject:item.userID]) {
            continue;
        }
        switch (self.filterMode) {
            case DYYYBatchFilterModeOneWay:
                if (item.isMutual) continue;
                break;
            case DYYYBatchFilterModeMutual:
                if (!item.isMutual) continue;
                break;
            case DYYYBatchFilterModeSpecial:
                if (!item.isSpecial) continue;
                break;
            case DYYYBatchFilterModeInvalid:
                if (!item.isInvalid) continue;
                break;
            case DYYYBatchFilterModeAll:
            default:
                break;
        }

        if (kw.length > 0) {
            BOOL matched = ([item.displayName.lowercaseString containsString:kw] ||
                            [item.nickname.lowercaseString containsString:kw] ||
                            [item.alias.lowercaseString containsString:kw] ||
                            [item.userID.lowercaseString containsString:kw]);
            if (!matched) continue;
        }
        [result addObject:item];
    }

    self.filteredItems = result;
    self.emptyStateLabel.hidden = (self.filteredItems.count > 0);
    [self.tableView reloadData];
    [self updateHeaderAndFooterStatus];
}

- (void)updateChipStyles {
    UIColor *activeBg = [UIColor colorWithRed:0.996 green:0.173 blue:0.333 alpha:0.12];
    UIColor *activeText = [UIColor colorWithRed:0.996 green:0.173 blue:0.333 alpha:1.0];
    UIColor *normalBg = [UIColor secondarySystemBackgroundColor];
    UIColor *normalText = [UIColor secondaryLabelColor];

    for (UIButton *btn in self.filterButtons) {
        BOOL active = (btn.tag == self.filterMode);
        btn.backgroundColor = active ? activeBg : normalBg;
        [btn setTitleColor:active ? activeText : normalText forState:UIControlStateNormal];
    }
}

- (void)updateProtectStyles {
    void (^styleBtn)(UIButton *, BOOL, NSString *) = ^(UIButton *btn, BOOL on, NSString *name) {
        NSString *prefix = on ? @"✓ " : @"○ ";
        [btn setTitle:[prefix stringByAppendingString:name] forState:UIControlStateNormal];
        if (on) {
            btn.backgroundColor = [UIColor colorWithRed:0.14 green:0.65 blue:0.42 alpha:0.14];
            [btn setTitleColor:[UIColor colorWithRed:0.12 green:0.58 blue:0.36 alpha:1.0] forState:UIControlStateNormal];
        } else {
            btn.backgroundColor = [UIColor tertiarySystemFillColor];
            [btn setTitleColor:[UIColor secondaryLabelColor] forState:UIControlStateNormal];
        }
    };
    styleBtn(self.protectMutualBtn, self.protectMutual, @"互关");
    styleBtn(self.protectSpecialBtn, self.protectSpecial, @"特别关注");
    styleBtn(self.protectTopBtn, self.protectTop, @"置顶");
}

- (void)updateHeaderAndFooterStatus {
    NSUInteger selectedCount = self.selectedUserIDs.count;
    NSUInteger loadedCount = self.allItems.count;
    NSUInteger shownCount = self.filteredItems.count;

    if (shownCount == loadedCount) {
        self.navSubtitleLabel.text = [NSString stringWithFormat:@"已加载 %lu 人 · 已选 %lu 人",
                                      (unsigned long)loadedCount, (unsigned long)selectedCount];
    } else {
        self.navSubtitleLabel.text = [NSString stringWithFormat:@"当前 %lu/%lu 人 · 已选 %lu 人",
                                      (unsigned long)shownCount, (unsigned long)loadedCount, (unsigned long)selectedCount];
    }

    [self.unfollowButton setTitle:[NSString stringWithFormat:@"取消关注 (%lu)", (unsigned long)selectedCount]
                         forState:UIControlStateNormal];
    self.unfollowButton.enabled = (selectedCount > 0 && !self.isExecuting);
    self.unfollowButton.alpha = self.unfollowButton.enabled ? 1.0 : 0.45;

    // 计算当前可全选项是否已全选
    NSUInteger eligibleCount = 0;
    NSUInteger eligibleSelectedCount = 0;
    for (DYYYBatchFollowItem *item in self.filteredItems) {
        if (![self isItemProtected:item]) {
            eligibleCount++;
            if ([self.selectedUserIDs containsObject:item.userID]) {
                eligibleSelectedCount++;
            }
        }
    }
    BOOL allEligibleSelected = (eligibleCount > 0 && eligibleSelectedCount == eligibleCount);
    [self.selectAllButton setTitle:allEligibleSelected ? @"取消全选" : @"全选当前" forState:UIControlStateNormal];

    // Load more / load all 状态
    BOOL hasMore = [self vmHasMore];
    if (self.isAutoLoadingAll) {
        self.loadAllBarButton.title = @"停止加载";
        self.loadAllBarButton.enabled = YES;
        [self.footerLoadMoreButton setTitle:[NSString stringWithFormat:@"正在自动加载更多关注（已加载 %lu 人）...", (unsigned long)loadedCount]
                                   forState:UIControlStateNormal];
        self.footerLoadMoreButton.enabled = NO;
    } else if (hasMore) {
        self.loadAllBarButton.title = @"加载全部";
        self.loadAllBarButton.enabled = !self.isExecuting;
        [self.footerLoadMoreButton setTitle:@"点击加载更多关注（或点右上角「加载全部」）" forState:UIControlStateNormal];
        self.footerLoadMoreButton.enabled = !self.isExecuting;
    } else {
        self.loadAllBarButton.title = @"已全部加载";
        self.loadAllBarButton.enabled = NO;
        [self.footerLoadMoreButton setTitle:[NSString stringWithFormat:@"已加载全部 %lu 位关注用户", (unsigned long)loadedCount]
                                   forState:UIControlStateNormal];
        self.footerLoadMoreButton.enabled = NO;
    }
}

#pragma mark - Actions

- (void)closeTapped {
    if (self.isExecuting) {
        [self stopExecutionTapped];
        return;
    }
    [self stopAutoLoadingAll];
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)filterChipTapped:(UIButton *)sender {
    self.filterMode = (DYYYBatchFilterMode)sender.tag;
    [self updateChipStyles];
    [self applyFiltersAndReload];
}

- (void)toggleProtectMutual {
    self.protectMutual = !self.protectMutual;
    [self updateProtectStyles];
    [self.tableView reloadData];
    [self updateHeaderAndFooterStatus];
}

- (void)toggleProtectSpecial {
    self.protectSpecial = !self.protectSpecial;
    [self updateProtectStyles];
    [self.tableView reloadData];
    [self updateHeaderAndFooterStatus];
}

- (void)toggleProtectTop {
    self.protectTop = !self.protectTop;
    [self updateProtectStyles];
    [self.tableView reloadData];
    [self updateHeaderAndFooterStatus];
}

- (void)selectAllCurrentTapped {
    NSUInteger eligibleCount = 0;
    NSUInteger eligibleSelectedCount = 0;
    for (DYYYBatchFollowItem *item in self.filteredItems) {
        if (![self isItemProtected:item]) {
            eligibleCount++;
            if ([self.selectedUserIDs containsObject:item.userID]) {
                eligibleSelectedCount++;
            }
        }
    }
    BOOL allEligibleSelected = (eligibleCount > 0 && eligibleSelectedCount == eligibleCount);
    if (allEligibleSelected) {
        for (DYYYBatchFollowItem *item in self.filteredItems) {
            [self.selectedUserIDs removeObject:item.userID];
        }
    } else {
        NSUInteger skippedProtected = 0;
        for (DYYYBatchFollowItem *item in self.filteredItems) {
            if ([self isItemProtected:item]) {
                skippedProtected++;
                continue;
            }
            [self.selectedUserIDs addObject:item.userID];
        }
        if (eligibleCount == 0 && skippedProtected > 0) {
            [DYYYUtils showToast:@"当前列表均受上方「全选保护」保护，可关闭保护或手动点选"];
        }
    }
    [self.tableView reloadData];
    [self updateHeaderAndFooterStatus];
}

- (void)invertSelectionTapped {
    for (DYYYBatchFollowItem *item in self.filteredItems) {
        if ([self.selectedUserIDs containsObject:item.userID]) {
            [self.selectedUserIDs removeObject:item.userID];
        } else if (![self isItemProtected:item]) {
            [self.selectedUserIDs addObject:item.userID];
        }
    }
    [self.tableView reloadData];
    [self updateHeaderAndFooterStatus];
}

#pragma mark - Pagination (Load More / Load All)

- (void)triggerNativeLoadMore {
    if ([self vmIsRequestOnAir]) {
        return;
    }
    id vc = self.followListVC;
    SEL vcLoadMore = NSSelectorFromString(@"loadMoreDataForFirstLoad:");
    if (vc && [vc respondsToSelector:vcLoadMore]) {
        ((void (*)(id, SEL, BOOL))objc_msgSend)(vc, vcLoadMore, NO);
        return;
    }
    id vm = self.userListViewModel;
    SEL vmLoadMore = NSSelectorFromString(@"loadMoreListData:vcdAuthFirstTime:completion:");
    if (vm && [vm respondsToSelector:vmLoadMore]) {
        ((void (*)(id, SEL, BOOL, BOOL, id))objc_msgSend)(vm, vmLoadMore, NO, NO, nil);
    }
}

- (void)loadMoreOnceTapped {
    if (![self vmHasMore]) return;
    [self triggerNativeLoadMore];
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) return;
        [strongSelf syncModelsFromViewModel];
        [strongSelf applyFiltersAndReload];
    });
}

- (void)toggleLoadAllTapped {
    if (self.isAutoLoadingAll) {
        [self stopAutoLoadingAll];
        [self updateHeaderAndFooterStatus];
        return;
    }
    if (![self vmHasMore]) {
        [DYYYUtils showToast:@"已加载全部关注用户"];
        return;
    }

    self.isAutoLoadingAll = YES;
    self.loadStallTicks = 0;
    NSArray *raw = DYYYSafeObj(self.userListViewModel, NSSelectorFromString(@"modelsArray"));
    self.lastLoadedRawCount = [raw isKindOfClass:[NSArray class]] ? (NSInteger)raw.count : 0;
    [self updateHeaderAndFooterStatus];
    [self triggerNativeLoadMore];

    __weak typeof(self) weakSelf = self;
    self.loadPollTimer = [NSTimer scheduledTimerWithTimeInterval:0.45 repeats:YES block:^(__unused NSTimer *timer) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf || !strongSelf.isAutoLoadingAll) {
            return;
        }
        NSArray *curRaw = DYYYSafeObj(strongSelf.userListViewModel, NSSelectorFromString(@"modelsArray"));
        NSInteger curCount = [curRaw isKindOfClass:[NSArray class]] ? (NSInteger)curRaw.count : 0;
        if (curCount != strongSelf.lastLoadedRawCount) {
            strongSelf.lastLoadedRawCount = curCount;
            strongSelf.loadStallTicks = 0;
            [strongSelf syncModelsFromViewModel];
            [strongSelf applyFiltersAndReload];
        } else {
            strongSelf.loadStallTicks++;
        }

        if (![strongSelf vmHasMore]) {
            [strongSelf syncModelsFromViewModel];
            [strongSelf stopAutoLoadingAll];
            [strongSelf applyFiltersAndReload];
            [DYYYUtils showToast:[NSString stringWithFormat:@"已全部加载完成，共 %lu 人", (unsigned long)strongSelf.allItems.count]];
            return;
        }

        // 连续 14 次（约 6.3 秒）数量无增长且无进行中请求则停止，防止接口限流空转
        if (strongSelf.loadStallTicks >= 14 && ![strongSelf vmIsRequestOnAir]) {
            [strongSelf stopAutoLoadingAll];
            [strongSelf updateHeaderAndFooterStatus];
            [DYYYUtils showToast:@"暂时没有更多可加载的数据，可稍后再试"];
            return;
        }

        if (![strongSelf vmIsRequestOnAir]) {
            [strongSelf triggerNativeLoadMore];
        }
    }];
}

- (void)stopAutoLoadingAll {
    self.isAutoLoadingAll = NO;
    if (self.loadPollTimer) {
        [self.loadPollTimer invalidate];
        self.loadPollTimer = nil;
    }
}

#pragma mark - Batch Unfollow Execution Engine

- (void)startBatchUnfollowTapped {
    if (self.isExecuting || self.selectedUserIDs.count == 0) {
        return;
    }
    [self stopAutoLoadingAll];

    NSMutableArray<DYYYBatchFollowItem *> *targets = [NSMutableArray array];
    NSUInteger mutualCount = 0;
    NSUInteger specialCount = 0;
    for (DYYYBatchFollowItem *item in self.allItems) {
        if ([self.selectedUserIDs containsObject:item.userID] && !item.isUnfollowed) {
            [targets addObject:item];
            if (item.isMutual) mutualCount++;
            if (item.isSpecial) specialCount++;
        }
    }
    if (targets.count == 0) {
        [self updateHeaderAndFooterStatus];
        return;
    }

    NSMutableString *msg = [NSMutableString stringWithFormat:@"确定要依次取消关注选中的 %lu 位用户吗？", (unsigned long)targets.count];
    if (mutualCount > 0 || specialCount > 0) {
        [msg appendFormat:@"\n\n⚠️ 其中包含 %lu 位互关、%lu 位特别关注用户。", (unsigned long)mutualCount, (unsigned long)specialCount];
    }
    [msg appendString:@"\n\n为避免触发风控，插件会逐条安全执行（每条间隔约 0.4 秒），过程中可随时点击停止。"];

    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"确认批量取消关注"
                                                                   message:msg
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"开始清理" style:UIAlertActionStyleDestructive handler:^(__unused UIAlertAction *action) {
        [weakSelf beginExecutionWithTargets:targets];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)beginExecutionWithTargets:(NSMutableArray<DYYYBatchFollowItem *> *)targets {
    self.isExecuting = YES;
    self.stopRequested = NO;
    self.executionQueue = targets;
    self.executionIndex = 0;
    self.successCount = 0;
    self.failCount = 0;
    self.consecutiveErrorCount = 0;
    self.currentTargetUID = nil;
    self.currentStepToken++;

    gDYYYActiveBatchUnfollowVC = self;
    gDYYYBatchUnfollowActive = YES;

    [self showProgressOverlay];
    [self updateHeaderAndFooterStatus];
    [self executeNextTarget];
}

- (void)showProgressOverlay {
    if (self.progressOverlay) {
        [self.progressOverlay removeFromSuperview];
    }

    UIView *overlay = [[UIView alloc] initWithFrame:self.view.bounds];
    overlay.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.45];
    overlay.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:overlay];
    self.progressOverlay = overlay;

    UIView *card = [[UIView alloc] init];
    card.backgroundColor = [UIColor secondarySystemBackgroundColor];
    card.layer.cornerRadius = 16.0;
    card.translatesAutoresizingMaskIntoConstraints = NO;
    [overlay addSubview:card];

    self.progressTitleLabel = [[UILabel alloc] init];
    self.progressTitleLabel.font = [UIFont systemFontOfSize:16.0 weight:UIFontWeightSemibold];
    self.progressTitleLabel.textColor = [UIColor labelColor];
    self.progressTitleLabel.textAlignment = NSTextAlignmentCenter;
    self.progressTitleLabel.text = @"正在批量清理关注...";
    self.progressTitleLabel.translatesAutoresizingMaskIntoConstraints = NO;

    self.progressDetailLabel = [[UILabel alloc] init];
    self.progressDetailLabel.font = [UIFont systemFontOfSize:13.0];
    self.progressDetailLabel.textColor = [UIColor secondaryLabelColor];
    self.progressDetailLabel.textAlignment = NSTextAlignmentCenter;
    self.progressDetailLabel.numberOfLines = 2;
    self.progressDetailLabel.translatesAutoresizingMaskIntoConstraints = NO;

    self.progressBar = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
    self.progressBar.progressTintColor = [UIColor colorWithRed:0.996 green:0.173 blue:0.333 alpha:1.0];
    self.progressBar.translatesAutoresizingMaskIntoConstraints = NO;

    self.progressStopButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.progressStopButton setTitle:@"停止清理" forState:UIControlStateNormal];
    [self.progressStopButton setTitleColor:[UIColor colorWithRed:0.996 green:0.173 blue:0.333 alpha:1.0] forState:UIControlStateNormal];
    self.progressStopButton.titleLabel.font = [UIFont systemFontOfSize:14.5 weight:UIFontWeightSemibold];
    self.progressStopButton.backgroundColor = [UIColor colorWithRed:0.996 green:0.173 blue:0.333 alpha:0.12];
    self.progressStopButton.layer.cornerRadius = 18.0;
    [self.progressStopButton addTarget:self action:@selector(stopExecutionTapped) forControlEvents:UIControlEventTouchUpInside];
    self.progressStopButton.translatesAutoresizingMaskIntoConstraints = NO;

    [card addSubview:self.progressTitleLabel];
    [card addSubview:self.progressDetailLabel];
    [card addSubview:self.progressBar];
    [card addSubview:self.progressStopButton];

    [NSLayoutConstraint activateConstraints:@[
        [card.centerXAnchor constraintEqualToAnchor:overlay.centerXAnchor],
        [card.centerYAnchor constraintEqualToAnchor:overlay.centerYAnchor],
        [card.widthAnchor constraintEqualToConstant:286.0],

        [self.progressTitleLabel.topAnchor constraintEqualToAnchor:card.topAnchor constant:22.0],
        [self.progressTitleLabel.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:16.0],
        [self.progressTitleLabel.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-16.0],

        [self.progressDetailLabel.topAnchor constraintEqualToAnchor:self.progressTitleLabel.bottomAnchor constant:10.0],
        [self.progressDetailLabel.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:16.0],
        [self.progressDetailLabel.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-16.0],

        [self.progressBar.topAnchor constraintEqualToAnchor:self.progressDetailLabel.bottomAnchor constant:16.0],
        [self.progressBar.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:20.0],
        [self.progressBar.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-20.0],

        [self.progressStopButton.topAnchor constraintEqualToAnchor:self.progressBar.bottomAnchor constant:20.0],
        [self.progressStopButton.centerXAnchor constraintEqualToAnchor:card.centerXAnchor],
        [self.progressStopButton.widthAnchor constraintEqualToConstant:130.0],
        [self.progressStopButton.heightAnchor constraintEqualToConstant:36.0],
        [self.progressStopButton.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-18.0],
    ]];
}

- (void)stopExecutionTapped {
    self.stopRequested = YES;
    [self.progressStopButton setTitle:@"正在停止..." forState:UIControlStateNormal];
    self.progressStopButton.enabled = NO;
}

- (void)executeNextTarget {
    if (!self.isExecuting) return;

    if (self.stopRequested || self.executionIndex >= (NSInteger)self.executionQueue.count) {
        [self finishExecutionWithReason:self.stopRequested ? @"已手动停止清理" : nil];
        return;
    }

    DYYYBatchFollowItem *item = self.executionQueue[self.executionIndex];
    NSInteger total = (NSInteger)self.executionQueue.count;
    self.currentTargetUID = item.userID;
    self.currentStepToken++;
    NSUInteger expectedToken = self.currentStepToken;

    self.progressTitleLabel.text = [NSString stringWithFormat:@"正在清理 (%ld / %ld)", (long)(self.executionIndex + 1), (long)total];
    self.progressDetailLabel.text = [NSString stringWithFormat:@"%@\n成功 %ld · 失败 %ld",
                                     item.displayName, (long)self.successCount, (long)self.failCount];
    self.progressBar.progress = total > 0 ? ((float)self.executionIndex / (float)total) : 0.0f;

    // 直接调用抖音原生的 -[AWERelationListCellBaseViewModel unfollowUser]（不弹二次确认框，且走原生参数与埋点）
    SEL unfollowSel = NSSelectorFromString(@"unfollowUser");
    BOOL invoked = NO;
    if (item.cellViewModel && [item.cellViewModel respondsToSelector:unfollowSel]) {
        @try {
            ((void (*)(id, SEL))objc_msgSend)(item.cellViewModel, unfollowSel);
            invoked = YES;
        } @catch (__unused NSException *e) {
            invoked = NO;
        }
    }

    if (!invoked) {
        self.failCount++;
        self.executionIndex++;
        [self scheduleNextTargetAfterDelay:0.15];
        return;
    }

    // 超时兜底（6 秒内未收到 didFinishUnFollowUser 回调则检查状态并继续下一条）
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(6.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf || !strongSelf.isExecuting || strongSelf.currentStepToken != expectedToken) {
            return;
        }
        BOOL doneUnfollow = DYYYSafeBool(item.cellViewModel, NSSelectorFromString(@"isUnFollowed"))
            || (DYYYSafeLongLong(item.cellViewModel, NSSelectorFromString(@"followStatus")) == 0);
        if (doneUnfollow) {
            item.isUnfollowed = YES;
            [strongSelf.unfollowedUserIDs addObject:item.userID];
            [strongSelf.selectedUserIDs removeObject:item.userID];
            strongSelf.successCount++;
            strongSelf.consecutiveErrorCount = 0;
        } else {
            strongSelf.failCount++;
            strongSelf.consecutiveErrorCount++;
        }
        strongSelf.currentTargetUID = nil;
        strongSelf.executionIndex++;
        if (strongSelf.consecutiveErrorCount >= 3) {
            [strongSelf finishExecutionWithReason:@"连续 3 次请求超时/失败，已自动暂停以防风控"];
        } else {
            [strongSelf scheduleNextTargetAfterDelay:0.4];
        }
    });
}

- (void)handleUnfollowCallbackForUser:(id _Nullable)user status:(long long)status error:(NSError *_Nullable)error {
    if (!self.isExecuting || self.currentTargetUID.length == 0) {
        return;
    }

    NSString *cbUID = DYYYNonEmptyString(DYYYSafeObj(user, NSSelectorFromString(@"userID")));
    if (cbUID.length > 0 && ![cbUID isEqualToString:self.currentTargetUID]) {
        return;
    }

    DYYYBatchFollowItem *item = (self.executionIndex < (NSInteger)self.executionQueue.count) ? self.executionQueue[self.executionIndex] : nil;
    self.currentStepToken++; // 取消当前超时定时器
    self.currentTargetUID = nil;

    if (!error && status == 0) {
        if (item) {
            item.isUnfollowed = YES;
            [self.unfollowedUserIDs addObject:item.userID];
            [self.selectedUserIDs removeObject:item.userID];
        }
        self.successCount++;
        self.consecutiveErrorCount = 0;
    } else {
        self.failCount++;
        self.consecutiveErrorCount++;
    }

    self.executionIndex++;
    NSInteger total = (NSInteger)self.executionQueue.count;
    self.progressBar.progress = total > 0 ? ((float)self.executionIndex / (float)total) : 1.0f;

    if (self.consecutiveErrorCount >= 3) {
        NSString *errText = error.localizedDescription.length > 0 ? error.localizedDescription : @"可能触发操作频繁限制";
        [self finishExecutionWithReason:[NSString stringWithFormat:@"连续失败 3 次已自动暂停（%@）", errText]];
        return;
    }

    [self scheduleNextTargetAfterDelay:0.40];
}

- (void)scheduleNextTargetAfterDelay:(NSTimeInterval)delay {
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [weakSelf executeNextTarget];
    });
}

- (void)finishExecutionWithReason:(NSString *_Nullable)reason {
    self.isExecuting = NO;
    self.stopRequested = NO;
    self.currentTargetUID = nil;
    self.currentStepToken++;
    gDYYYBatchUnfollowActive = NO;
    if (gDYYYActiveBatchUnfollowVC == self) {
        gDYYYActiveBatchUnfollowVC = nil;
    }

    if (self.progressOverlay) {
        [self.progressOverlay removeFromSuperview];
        self.progressOverlay = nil;
    }

    [self syncModelsFromViewModel];
    [self applyFiltersAndReload];

    NSString *title = reason.length > 0 ? @"清理已暂停" : @"批量清理完成";
    NSString *msg = reason.length > 0
        ? [NSString stringWithFormat:@"%@\n\n成功取消关注：%ld 人\n失败：%ld 人", reason, (long)self.successCount, (long)self.failCount]
        : [NSString stringWithFormat:@"成功取消关注：%ld 人\n失败：%ld 人", (long)self.successCount, (long)self.failCount];

    UIAlertController *done = [UIAlertController alertControllerWithTitle:title
                                                                  message:msg
                                                           preferredStyle:UIAlertControllerStyleAlert];
    [done addAction:[UIAlertAction actionWithTitle:@"知道了" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:done animated:YES completion:nil];
}

#pragma mark - UISearchBarDelegate

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText {
    self.searchKeyword = searchText ?: @"";
    [self applyFiltersAndReload];
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar {
    [searchBar resignFirstResponder];
}

#pragma mark - UITableViewDataSource & Delegate

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)self.filteredItems.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    DYYYBatchFollowUserCell *cell = [tableView dequeueReusableCellWithIdentifier:@"DYYYBatchFollowUserCell" forIndexPath:indexPath];
    DYYYBatchFollowItem *item = self.filteredItems[indexPath.row];
    BOOL isSelected = [self.selectedUserIDs containsObject:item.userID];
    BOOL isProtected = [self isItemProtected:item];
    [cell configureWithItem:item selected:isSelected protectedHint:isProtected];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    if (self.isExecuting) return;
    DYYYBatchFollowItem *item = self.filteredItems[indexPath.row];
    if ([self.selectedUserIDs containsObject:item.userID]) {
        [self.selectedUserIDs removeObject:item.userID];
    } else {
        [self.selectedUserIDs addObject:item.userID];
    }
    [tableView reloadRowsAtIndexPaths:@[indexPath] withRowAnimation:UITableViewRowAnimationNone];
    [self updateHeaderAndFooterStatus];
}

@end
