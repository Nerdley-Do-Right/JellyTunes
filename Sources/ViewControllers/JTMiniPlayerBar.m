#import "JTMiniPlayerBar.h"
#import "JTAudioPlayer.h"
#import "JTImageCache.h"
#import "JTSettings.h"
#import "JTTheme.h"
#import "JTUIHelpers.h"
#import <QuartzCore/QuartzCore.h>

@interface JTMiniPlayerBar ()
@property (nonatomic, strong) UIImageView *bgView;
@property (nonatomic, strong) UIImageView *artView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *artistLabel;
@property (nonatomic, strong) UIButton *playPauseButton;
@property (nonatomic, strong) UIButton *nextButton;
@end

@implementation JTMiniPlayerBar

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.clipsToBounds = YES;

        _bgView = [[UIImageView alloc] initWithFrame:self.bounds];
        _bgView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [self addSubview:_bgView];

        _artView = [[UIImageView alloc] initWithFrame:CGRectZero];
        _artView.contentMode = UIViewContentModeScaleAspectFill;
        _artView.clipsToBounds = YES;
        _artView.backgroundColor = [UIColor colorWithWhite:0.15 alpha:1.0];
        _artView.layer.cornerRadius = 4.0;
        _artView.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.2].CGColor;
        _artView.layer.borderWidth = 1.0;
        [self addSubview:_artView];

        _titleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _titleLabel.font = [UIFont boldSystemFontOfSize:13.0];
        _titleLabel.textColor = [UIColor whiteColor];
        _titleLabel.backgroundColor = [UIColor clearColor];
        [self addSubview:_titleLabel];

        _artistLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _artistLabel.font = [UIFont systemFontOfSize:11.0];
        _artistLabel.textColor = [UIColor colorWithWhite:0.82 alpha:1.0];
        _artistLabel.backgroundColor = [UIColor clearColor];
        [self addSubview:_artistLabel];

        _playPauseButton = [UIButton buttonWithType:UIButtonTypeCustom];
        [_playPauseButton setImage:[JTUIHelpers playerIconNamed:@"play" color:[UIColor whiteColor]] forState:UIControlStateNormal];
        [_playPauseButton addTarget:self action:@selector(playPauseTapped) forControlEvents:UIControlEventTouchUpInside];
        [self addSubview:_playPauseButton];

        _nextButton = [UIButton buttonWithType:UIButtonTypeCustom];
        [_nextButton setImage:[JTUIHelpers playerIconNamed:@"next" color:[UIColor whiteColor]] forState:UIControlStateNormal];
        [_nextButton addTarget:self action:@selector(nextTapped) forControlEvents:UIControlEventTouchUpInside];
        [self addSubview:_nextButton];

        UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(barTapped)];
        [self addGestureRecognizer:tap];

        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(refreshFromPlayer)
                                                     name:JTAudioPlayerStateDidChangeNotification
                                                   object:nil];
        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(refreshFromPlayer)
                                                     name:JTSettingsDidChangeNotification
                                                   object:nil];
        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(applyTheme)
                                                     name:JTThemeDidChangeNotification
                                                   object:nil];

        [self applyTheme];
        [self refreshFromPlayer];
    }
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;

    BOOL showArt = [JTSettings sharedSettings].showAlbumArt;
    self.artView.hidden = !showArt;

    CGFloat textX = 10.0;
    if (showArt) {
        CGFloat artSize = h - 10.0;
        self.artView.frame = CGRectMake(8.0, 5.0, artSize, artSize);
        textX = 8.0 + artSize + 10.0;
    }

    CGFloat btnW = 40.0;
    self.nextButton.frame = CGRectMake(w - btnW - 4.0, 0, btnW, h);
    self.playPauseButton.frame = CGRectMake(w - btnW * 2 - 4.0, 0, btnW, h);

    CGFloat textW = CGRectGetMinX(self.playPauseButton.frame) - textX - 6.0;
    self.titleLabel.frame = CGRectMake(textX, 7.0, textW, 18.0);
    self.artistLabel.frame = CGRectMake(textX, 25.0, textW, 16.0);
}

- (void)applyTheme {
    JTTheme *theme = [JTTheme currentTheme];
    CGFloat h = self.bounds.size.height > 0 ? self.bounds.size.height : 48.0;
    self.bgView.image = theme.isRainbowTheme
        ? [JTUIHelpers glossyRainbowBarImageWithHeight:h darkOverlay:0.42]
        : [JTUIHelpers glossyBarImageWithTopColor:theme.miniPlayerTopColor
                                       bottomColor:theme.miniPlayerBottomColor
                                            height:h];
}

- (void)refreshFromPlayer {
    JTAudioPlayer *player = [JTAudioPlayer sharedPlayer];
    JTTrack *track = player.currentTrack;
    if (!track) {
        self.hidden = YES;
        return;
    }
    self.hidden = NO;
    self.titleLabel.text = track.title;
    self.artistLabel.text = track.artist;
    [_playPauseButton setImage:[JTUIHelpers playerIconNamed:(player.isPlaying ? @"pause" : @"play") color:[UIColor whiteColor]]
                      forState:UIControlStateNormal];

    [self setNeedsLayout];

    if ([JTSettings sharedSettings].showAlbumArt) {
        self.artView.image = nil;
        __weak typeof(self) weakSelf = self;
        NSString *trackId = track.itemId;
        [[JTImageCache sharedCache] loadImageForItemId:[track artworkItemId] maxWidth:120 completion:^(UIImage *image) {
            if ([[JTAudioPlayer sharedPlayer].currentTrack.itemId isEqualToString:trackId]) {
                weakSelf.artView.image = image;
            }
        }];
    }
}

- (void)playPauseTapped {
    [[JTAudioPlayer sharedPlayer] togglePlayPause];
}

- (void)nextTapped {
    [[JTAudioPlayer sharedPlayer] nextTrack];
}

- (void)barTapped {
    if (self.onTapBar) self.onTapBar();
}

@end
