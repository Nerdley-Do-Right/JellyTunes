#import "JTNowPlayingViewController.h"
#import "JTAudioPlayer.h"
#import "JTImageCache.h"
#import "JTDownloadManager.h"
#import "JTJellyfinClient.h"
#import "JTSettings.h"
#import "JTTheme.h"
#import "JTUIHelpers.h"
#import <QuartzCore/QuartzCore.h>

@interface JTQueueViewController : UITableViewController
@end

@implementation JTQueueViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Up Next";
    [JTUIHelpers configureClassicViewController:self];
    [JTUIHelpers applyThemeToNavigationBar:self.navigationController.navigationBar];
    [JTUIHelpers applyThemeToTableView:self.tableView];

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone
                                                                                           target:self
                                                                                           action:@selector(closeTapped)];

    [[NSNotificationCenter defaultCenter] addObserver:self.tableView
                                             selector:@selector(reloadData)
                                                 name:JTAudioPlayerQueueDidChangeNotification
                                               object:nil];

    [[NSNotificationCenter defaultCenter] addObserver:self.tableView
                                             selector:@selector(reloadData)
                                                 name:JTAudioPlayerStateDidChangeNotification
                                               object:nil];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self.tableView];
}

- (void)closeTapped {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return [JTAudioPlayer sharedPlayer].queue.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cid = @"QueueCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cid];
    }
    [JTUIHelpers styleCell:cell];

    JTAudioPlayer *player = [JTAudioPlayer sharedPlayer];
    JTTrack *track = player.queue[indexPath.row];
    BOOL isCurrent = (indexPath.row == player.currentIndex);

    cell.textLabel.text = isCurrent ? [NSString stringWithFormat:@"> %@", track.title] : track.title;
    cell.textLabel.font = isCurrent ? [UIFont boldSystemFontOfSize:15.0] : [UIFont systemFontOfSize:15.0];
    if (isCurrent) {
        cell.textLabel.textColor = [JTTheme currentTheme].accentColor;
    }
    cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ • %@", track.artist, [track formattedDuration]];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    [[JTAudioPlayer sharedPlayer] playIndex:indexPath.row];
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath {
    return YES;
}

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)editingStyle forRowAtIndexPath:(NSIndexPath *)indexPath {
    if (editingStyle == UITableViewCellEditingStyleDelete) {
        [[JTAudioPlayer sharedPlayer] removeTrackAtIndex:indexPath.row];
    }
}

@end

#pragma mark - JTNowPlayingViewController

@interface JTNowPlayingViewController ()
@property (nonatomic, strong) UIImageView *artworkView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *artistAlbumLabel;
@property (nonatomic, strong) UILabel *sourceBadgeLabel;

@property (nonatomic, strong) UISlider *progressSlider;
@property (nonatomic, strong) UILabel *elapsedLabel;
@property (nonatomic, strong) UILabel *remainingLabel;
@property (nonatomic, assign) BOOL isScrubbing;

@property (nonatomic, strong) UIButton *prevButton;
@property (nonatomic, strong) UIButton *playPauseButton;
@property (nonatomic, strong) UIButton *nextButton;
@property (nonatomic, strong) UIButton *shuffleButton;
@property (nonatomic, strong) UIButton *repeatButton;
@property (nonatomic, strong) UIButton *favoriteButton;
@property (nonatomic, strong) UIButton *downloadButton;
@end

@implementation JTNowPlayingViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Now Playing";
    [JTUIHelpers configureClassicViewController:self];
    [JTUIHelpers applyThemeToNavigationBar:self.navigationController.navigationBar];

    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Close"
                                                                             style:UIBarButtonItemStylePlain
                                                                            target:self
                                                                            action:@selector(closeTapped)];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Queue"
                                                                              style:UIBarButtonItemStylePlain
                                                                             target:self
                                                                             action:@selector(queueTapped)];

    JTTheme *theme = [JTTheme currentTheme];

    self.artworkView = [[UIImageView alloc] initWithFrame:CGRectZero];
    self.artworkView.contentMode = UIViewContentModeScaleAspectFit;
    self.artworkView.backgroundColor = [UIColor colorWithWhite:0.12 alpha:1.0];
    self.artworkView.layer.cornerRadius = 8.0;
    self.artworkView.layer.masksToBounds = YES;
    self.artworkView.layer.borderWidth = 1.0;
    self.artworkView.layer.borderColor = theme.cellSeparatorColor.CGColor;
    [self.view addSubview:self.artworkView];

    self.titleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.titleLabel.font = [UIFont boldSystemFontOfSize:19.0];
    self.titleLabel.textAlignment = NSTextAlignmentCenter;
    self.titleLabel.textColor = theme.primaryTextColor;
    self.titleLabel.backgroundColor = [UIColor clearColor];
    [self.view addSubview:self.titleLabel];

    self.artistAlbumLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.artistAlbumLabel.font = [UIFont systemFontOfSize:14.0];
    self.artistAlbumLabel.textAlignment = NSTextAlignmentCenter;
    self.artistAlbumLabel.textColor = theme.secondaryTextColor;
    self.artistAlbumLabel.backgroundColor = [UIColor clearColor];
    [self.view addSubview:self.artistAlbumLabel];

    self.sourceBadgeLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.sourceBadgeLabel.font = [UIFont boldSystemFontOfSize:11.0];
    self.sourceBadgeLabel.textAlignment = NSTextAlignmentCenter;
    self.sourceBadgeLabel.textColor = theme.accentColor;
    self.sourceBadgeLabel.backgroundColor = [UIColor clearColor];
    [self.view addSubview:self.sourceBadgeLabel];

    self.progressSlider = [[UISlider alloc] initWithFrame:CGRectZero];
    self.progressSlider.minimumTrackTintColor = theme.accentColor;
    [self.progressSlider addTarget:self action:@selector(sliderTouchDown) forControlEvents:UIControlEventTouchDown];
    [self.progressSlider addTarget:self action:@selector(sliderValueChanged) forControlEvents:UIControlEventValueChanged];
    [self.progressSlider addTarget:self action:@selector(sliderTouchUp) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
    [self.view addSubview:self.progressSlider];

    self.elapsedLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.elapsedLabel.font = [UIFont systemFontOfSize:12.0];
    self.elapsedLabel.textColor = theme.secondaryTextColor;
    self.elapsedLabel.backgroundColor = [UIColor clearColor];
    [self.view addSubview:self.elapsedLabel];

    self.remainingLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.remainingLabel.font = [UIFont systemFontOfSize:12.0];
    self.remainingLabel.textAlignment = NSTextAlignmentRight;
    self.remainingLabel.textColor = theme.secondaryTextColor;
    self.remainingLabel.backgroundColor = [UIColor clearColor];
    [self.view addSubview:self.remainingLabel];

    UIColor *prevTop = theme.isRainbowTheme ? [UIColor colorWithRed:0.66 green:0.11 blue:0.27 alpha:1.0] : theme.miniPlayerTopColor;
    UIColor *prevBot = theme.isRainbowTheme ? [UIColor colorWithRed:0.39 green:0.05 blue:0.15 alpha:1.0] : theme.miniPlayerBottomColor;
    UIColor *playTop = theme.isRainbowTheme ? [UIColor colorWithRed:0.84 green:0.14 blue:0.35 alpha:1.0] : theme.navBarTopColor;
    UIColor *playBot = theme.isRainbowTheme ? [UIColor colorWithRed:0.51 green:0.07 blue:0.21 alpha:1.0] : theme.navBarBottomColor;
    UIColor *nextTop = theme.isRainbowTheme ? [UIColor colorWithRed:0.08 green:0.52 blue:0.36 alpha:1.0] : theme.miniPlayerTopColor;
    UIColor *nextBot = theme.isRainbowTheme ? [UIColor colorWithRed:0.04 green:0.30 blue:0.21 alpha:1.0] : theme.miniPlayerBottomColor;

    self.prevButton = [JTUIHelpers makeGlossyButtonWithTitle:nil topColor:prevTop bottomColor:prevBot];
    [self.prevButton setImage:[JTUIHelpers playerIconNamed:@"prev" color:[UIColor whiteColor]] forState:UIControlStateNormal];
    [self.prevButton addTarget:self action:@selector(prevTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.prevButton];

    self.playPauseButton = [JTUIHelpers makeGlossyButtonWithTitle:nil topColor:playTop bottomColor:playBot];
    [self.playPauseButton setImage:[JTUIHelpers playerIconNamed:@"play" color:[UIColor whiteColor]] forState:UIControlStateNormal];
    [self.playPauseButton addTarget:self action:@selector(playPauseTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.playPauseButton];

    self.nextButton = [JTUIHelpers makeGlossyButtonWithTitle:nil topColor:nextTop bottomColor:nextBot];
    [self.nextButton setImage:[JTUIHelpers playerIconNamed:@"next" color:[UIColor whiteColor]] forState:UIControlStateNormal];
    [self.nextButton addTarget:self action:@selector(nextTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.nextButton];

    self.shuffleButton = [self makeSmallToggleButtonWithTitle:@"Shuffle" action:@selector(shuffleTapped)];
    self.repeatButton  = [self makeSmallToggleButtonWithTitle:@"Repeat: Off" action:@selector(repeatTapped)];
    self.favoriteButton = [self makeSmallToggleButtonWithTitle:@"Favorite" action:@selector(favoriteTapped)];
    self.downloadButton = [self makeSmallToggleButtonWithTitle:@"Download" action:@selector(downloadTapped)];
    [self.view addSubview:self.shuffleButton];
    [self.view addSubview:self.repeatButton];
    [self.view addSubview:self.favoriteButton];
    [self.view addSubview:self.downloadButton];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshAll) name:JTAudioPlayerStateDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshProgress) name:JTAudioPlayerProgressDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshAll) name:JTDownloadsDidUpdateNotification object:nil];

    [self refreshAll];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (UIButton *)makeSmallToggleButtonWithTitle:(NSString *)title action:(SEL)sel {
    JTTheme *theme = [JTTheme currentTheme];
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
    [btn setTitle:title forState:UIControlStateNormal];
    [btn setTitleColor:theme.primaryTextColor forState:UIControlStateNormal];
    btn.titleLabel.font = [UIFont boldSystemFontOfSize:12.0];
    btn.backgroundColor = theme.cellBackgroundColor;
    btn.layer.cornerRadius = 6.0;
    btn.layer.borderWidth = 1.0;
    btn.layer.borderColor = theme.cellSeparatorColor.CGColor;
    [btn addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat w = self.view.bounds.size.width;
    CGFloat h = self.view.bounds.size.height;

    BOOL showArt = [JTSettings sharedSettings].showAlbumArt;
    CGFloat pad = [JTUIHelpers isIPad] ? 32.0 : 16.0;
    CGFloat contentW = MIN(w - pad * 2, 460.0);
    CGFloat cx = floor((w - contentW) / 2.0);

    CGFloat smallH = 30.0;
    CGFloat smallY = h - 12.0 - smallH;
    CGFloat gapSmall = 6.0;
    CGFloat smallW = floor((contentW - gapSmall * 3.0) / 4.0);
    self.shuffleButton.frame  = CGRectMake(cx, smallY, smallW, smallH);
    self.repeatButton.frame   = CGRectMake(cx + (smallW + gapSmall), smallY, smallW, smallH);
    self.favoriteButton.frame = CGRectMake(cx + (smallW + gapSmall) * 2.0, smallY, smallW, smallH);
    self.downloadButton.frame = CGRectMake(cx + (smallW + gapSmall) * 3.0, smallY, smallW, smallH);

    CGFloat playH = 42.0;
    CGFloat transportY = smallY - 10.0 - playH;
    CGFloat gap = 14.0;
    CGFloat playW = MIN(88.0, floor((contentW - gap * 2) * 0.36));
    CGFloat btnW = MIN(72.0, floor((contentW - playW - gap * 2) * 0.5));
    CGFloat totalTransport = btnW * 2 + playW + gap * 2;
    CGFloat tx = floor((w - totalTransport) / 2.0);
    self.prevButton.frame      = CGRectMake(tx, transportY + 3.0, btnW, 36.0);
    self.playPauseButton.frame = CGRectMake(tx + btnW + gap, transportY, playW, playH);
    self.nextButton.frame      = CGRectMake(tx + btnW + gap + playW + gap, transportY + 3.0, btnW, 36.0);

    CGFloat timeY = transportY - 22.0;
    self.elapsedLabel.frame   = CGRectMake(cx, timeY, 70.0, 16.0);
    self.remainingLabel.frame = CGRectMake(cx + contentW - 70.0, timeY, 70.0, 16.0);

    CGFloat sliderY = timeY - 28.0;
    self.progressSlider.frame = CGRectMake(cx, sliderY, contentW, 28.0);

    CGFloat badgeY = sliderY - 20.0;
    self.sourceBadgeLabel.frame = CGRectMake(cx, badgeY, contentW, 16.0);

    CGFloat artistY = badgeY - 20.0;
    self.artistAlbumLabel.frame = CGRectMake(cx, artistY, contentW, 18.0);

    CGFloat titleY = artistY - 25.0;
    self.titleLabel.frame = CGRectMake(cx, titleY, contentW, 24.0);

    CGFloat availArtH = titleY - 18.0;
    if (showArt && availArtH >= 64.0) {
        CGFloat artSize = MIN(contentW, availArtH);
        CGFloat artY = floor((titleY - artSize) / 2.0);
        self.artworkView.hidden = NO;
        self.artworkView.frame = CGRectMake(floor((w - artSize) / 2.0), MAX(8.0, artY), artSize, artSize);
    } else {
        self.artworkView.hidden = YES;
    }
}

#pragma mark - Refresh

- (NSString *)formatSeconds:(NSTimeInterval)secs {
    NSInteger total = (NSInteger)MAX(0, round(secs));
    return [NSString stringWithFormat:@"%ld:%02ld", (long)(total / 60), (long)(total % 60)];
}

- (void)refreshAll {
    JTAudioPlayer *player = [JTAudioPlayer sharedPlayer];
    JTTrack *track = player.currentTrack;
    JTTheme *theme = [JTTheme currentTheme];

    if (!track) {
        self.titleLabel.text = @"Nothing Playing";
        self.artistAlbumLabel.text = @"";
        self.sourceBadgeLabel.text = @"";
        self.artworkView.image = nil;
        return;
    }

    self.titleLabel.text = track.title;
    self.artistAlbumLabel.text = [NSString stringWithFormat:@"%@ - %@", track.artist, track.album];
    [self.playPauseButton setImage:[JTUIHelpers playerIconNamed:(player.isPlaying ? @"pause" : @"play") color:[UIColor whiteColor]]
                          forState:UIControlStateNormal];

    if (player.isPlayingLocalFile) {
        self.sourceBadgeLabel.text = @"Offline Download";
    } else if ([JTSettings sharedSettings].streamingMode == JTStreamingModeAlwaysTranscode ||
               ([JTSettings sharedSettings].streamingMode == JTStreamingModeAuto && ![track isNativeIOS7AudioFormat])) {
        self.sourceBadgeLabel.text = [NSString stringWithFormat:@"Transcoding (%@ %ldk)",
                                      [[JTSettings sharedSettings].transcodeCodec uppercaseString],
                                      (long)([JTSettings sharedSettings].transcodeBitrate / 1000)];
    } else {
        self.sourceBadgeLabel.text = @"Direct Play";
    }

    [self.shuffleButton setTitleColor:(player.shuffleEnabled ? theme.accentColor : theme.primaryTextColor) forState:UIControlStateNormal];
    NSString *repTitle = @"Repeat: Off";
    if (player.repeatMode == JTRepeatModeAll) repTitle = @"Repeat: All";
    else if (player.repeatMode == JTRepeatModeOne) repTitle = @"Repeat: 1";
    [self.repeatButton setTitle:repTitle forState:UIControlStateNormal];
    [self.repeatButton setTitleColor:(player.repeatMode != JTRepeatModeOff ? theme.accentColor : theme.primaryTextColor) forState:UIControlStateNormal];

    BOOL isFav = track.isFavorite || [[JTJellyfinClient sharedClient] isLocalFavoriteItemId:track.itemId];
    [self.favoriteButton setTitle:(isFav ? @"★ Fav" : @"☆ Fav") forState:UIControlStateNormal];
    [self.favoriteButton setTitleColor:(isFav ? theme.accentColor : theme.primaryTextColor) forState:UIControlStateNormal];

    JTDownloadManager *dm = [JTDownloadManager sharedManager];
    BOOL isOffline = [JTSettings sharedSettings].offlineMode;
    if ([dm isTrackDownloaded:track.itemId]) {
        [self.downloadButton setTitle:@"Offline" forState:UIControlStateNormal];
        [self.downloadButton setTitleColor:theme.accentColor forState:UIControlStateNormal];
        self.downloadButton.enabled = YES;
        self.downloadButton.alpha = 1.0;
    } else if ([dm isTrackDownloading:track.itemId]) {
        [self.downloadButton setTitle:@"Saving..." forState:UIControlStateNormal];
        self.downloadButton.enabled = NO;
        self.downloadButton.alpha = 0.7;
    } else {
        [self.downloadButton setTitle:@"Download" forState:UIControlStateNormal];
        [self.downloadButton setTitleColor:(isOffline ? [UIColor grayColor] : theme.primaryTextColor) forState:UIControlStateNormal];
        self.downloadButton.enabled = !isOffline;
        self.downloadButton.alpha = isOffline ? 0.5 : 1.0;
    }

    if ([JTSettings sharedSettings].showAlbumArt) {
        self.artworkView.image = nil;
        __weak typeof(self) weakSelf = self;
        NSString *trackId = track.itemId;
        [[JTImageCache sharedCache] loadImageForItemId:[track artworkItemId] maxWidth:600 completion:^(UIImage *image) {
            if ([[JTAudioPlayer sharedPlayer].currentTrack.itemId isEqualToString:trackId]) {
                weakSelf.artworkView.image = image;
            }
        }];
    }

    [self refreshProgress];
    [self.view setNeedsLayout];
}

- (void)refreshProgress {
    if (self.isScrubbing) return;
    JTAudioPlayer *player = [JTAudioPlayer sharedPlayer];
    NSTimeInterval dur = MAX(1.0, player.duration);
    NSTimeInterval cur = MIN(dur, player.currentTime);
    self.progressSlider.minimumValue = 0.0;
    self.progressSlider.maximumValue = (float)dur;
    self.progressSlider.value = (float)cur;
    self.elapsedLabel.text = [self formatSeconds:cur];
    self.remainingLabel.text = [NSString stringWithFormat:@"-%@", [self formatSeconds:MAX(0, dur - cur)]];
}

#pragma mark - Actions

- (void)closeTapped {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)queueTapped {
    JTQueueViewController *q = [[JTQueueViewController alloc] initWithStyle:UITableViewStylePlain];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:q];
    [self presentViewController:nav animated:YES completion:nil];
}

- (void)prevTapped { [[JTAudioPlayer sharedPlayer] previousTrack]; }
- (void)playPauseTapped { [[JTAudioPlayer sharedPlayer] togglePlayPause]; }
- (void)nextTapped { [[JTAudioPlayer sharedPlayer] nextTrack]; }

- (void)shuffleTapped {
    JTAudioPlayer *p = [JTAudioPlayer sharedPlayer];
    p.shuffleEnabled = !p.shuffleEnabled;
    [self refreshAll];
}

- (void)repeatTapped {
    JTAudioPlayer *p = [JTAudioPlayer sharedPlayer];
    p.repeatMode = (JTRepeatMode)((p.repeatMode + 1) % 3);
    [self refreshAll];
}

- (void)favoriteTapped {
    JTTrack *track = [JTAudioPlayer sharedPlayer].currentTrack;
    if (!track) return;
    BOOL newVal = !(track.isFavorite || [[JTJellyfinClient sharedClient] isLocalFavoriteItemId:track.itemId]);
    track.isFavorite = newVal;
    [self refreshAll];
    __weak typeof(self) weakSelf = self;
    [[JTJellyfinClient sharedClient] setFavorite:newVal forItemId:track.itemId completion:^(BOOL success, NSError *error) {
        [weakSelf refreshAll];
    }];
}

- (void)downloadTapped {
    JTTrack *track = [JTAudioPlayer sharedPlayer].currentTrack;
    if (!track || [JTSettings sharedSettings].offlineMode) return;
    [[JTDownloadManager sharedManager] downloadTrack:track];
}

- (void)sliderTouchDown { self.isScrubbing = YES; }
- (void)sliderValueChanged {
    self.elapsedLabel.text = [self formatSeconds:self.progressSlider.value];
}
- (void)sliderTouchUp {
    self.isScrubbing = NO;
    [[JTAudioPlayer sharedPlayer] seekToTime:self.progressSlider.value];
}

@end
