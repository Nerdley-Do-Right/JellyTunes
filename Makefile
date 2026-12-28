ARCHS = armv7
TARGET = iphone:clang:6.1:6.0
SYSROOT = $(THEOS)/sdks/iPhoneOS6.1.sdk/iPhoneOS6.1.sdk
INSTALL_TARGET_PROCESSES = JellyTunes

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = JellyTunes

JellyTunes_FILES = \
	Sources/main.m \
	Sources/JTAppDelegate.m \
	Sources/Models/JTTrack.m \
	Sources/Models/JTAlbum.m \
	Sources/Models/JTArtist.m \
	Sources/Models/JTPlaylist.m \
	Sources/Services/JTSettings.m \
	Sources/Services/JTLogger.m \
	Sources/Services/JTJellyfinClient.m \
	Sources/Services/JTImageCache.m \
	Sources/Services/JTDownloadManager.m \
	Sources/Services/JTHTTPSAudioResourceLoader.m \
	Sources/Services/JTAudioPlayer.m \
	Sources/Theme/JTTheme.m \
	Sources/Theme/JTUIHelpers.m \
	Sources/ViewControllers/JTLoginViewController.m \
	Sources/ViewControllers/JTMusicLibraryViewController.m \
	Sources/ViewControllers/JTTrackListViewController.m \
	Sources/ViewControllers/JTPlaylistsViewController.m \
	Sources/ViewControllers/JTDownloadsViewController.m \
	Sources/ViewControllers/JTNowPlayingViewController.m \
	Sources/ViewControllers/JTMiniPlayerBar.m \
	Sources/ViewControllers/JTSettingsViewController.m \
	Sources/ViewControllers/JTErrorConsoleViewController.m

JellyTunes_FRAMEWORKS = UIKit Foundation CoreGraphics QuartzCore AVFoundation CoreMedia MediaPlayer Security SystemConfiguration
JellyTunes_CFLAGS = -fobjc-arc -isysroot $(SYSROOT) -ISources -ISources/Models -ISources/Services -ISources/Theme -ISources/ViewControllers
JellyTunes_LDFLAGS = -isysroot $(SYSROOT)

include $(THEOS_MAKE_PATH)/application.mk
