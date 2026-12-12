#import <UIKit/UIKit.h>

@class MTSignal;

/// The longest side, in pixels, and the JPEG quality of a photo sent from the share extension: the size of an HD photo
/// sent from a chat, which keeps the text of a screenshot sharp.
extern const CGFloat TGSharedPhotoMaxPixelSize;
extern const CGFloat TGSharedPhotoJPEGQuality;

@interface TGItemProviderSignals : NSObject

+ (NSArray<MTSignal *> *)itemSignalsForInputItems:(NSArray *)inputItems;
+ (NSData *)audioWaveform:(NSURL *)url;

@end
