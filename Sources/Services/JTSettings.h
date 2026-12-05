#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, JTStreamingMode) {
    JTStreamingModeAuto = 0,
    JTStreamingModeDirectPlayOnly = 1,
    JTStreamingModeAlwaysTranscode = 2
};

extern NSString * const JTSettingsDidChangeNotification;
extern NSString * const JTThemeDidChangeNotification;

@interface JTSettings : NSObject

+ (instancetype)sharedSettings;

@property (nonatomic, copy) NSString *serverURL;
@property (nonatomic, copy) NSString *username;
@property (nonatomic, copy) NSString *userId;
@property (nonatomic, copy) NSString *accessToken;
@property (nonatomic, readonly) NSString *deviceId;

@property (nonatomic, assign) BOOL allowUntrustedHTTPS;

@property (nonatomic, assign) BOOL showAlbumArt;

@property (nonatomic, assign) JTStreamingMode streamingMode;
@property (nonatomic, copy) NSString *transcodeCodec;
@property (nonatomic, assign) NSInteger transcodeBitrate;

@property (nonatomic, assign) BOOL preferDownloadedFiles;
@property (nonatomic, assign) BOOL offlineMode;

@property (nonatomic, assign) NSInteger selectedThemeIndex;

- (BOOL)isLoggedIn;

- (void)clearSession;

- (NSString *)streamingModeDescription;

@end
