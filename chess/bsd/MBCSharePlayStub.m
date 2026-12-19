// pearOS: SharePlay (GroupActivities) does not exist on pearOS.  Same ObjC API as the Swift MBCSharePlayManager of Apple's Chess,
// but a session is never joined: connected stays NO, so every SharePlay branch of the front end is skipped (as on a Mac without FaceTime).
// BSD-2-Clause.
#import "Chess-Swift.h"

@implementation StartSelectionMessage
@end

@implementation EndSelectionMessage
@end

@implementation SharePlaySettingsMessage
@end

@implementation SharePlayBoardStateMessage
- (instancetype)initWithFen:(NSString *)fen holding:(NSString *)holding moves:(NSString *)moves numMoves:(int32_t)numMoves
{
	if ((self = [super init])) {
		_fen = [fen copy]; _holding = [holding copy]; _moves = [moves copy]; _numMoves = numMoves;
	}
	return self;
}
@end

@implementation MBCSharePlayManager
+ (MBCSharePlayManager *)sharedInstance
{
	static MBCSharePlayManager *m; static dispatch_once_t once;
	dispatch_once(&once, ^{ m = [[MBCSharePlayManager alloc] init]; });
	return m;
}
- (instancetype)init { return [super init]; }
- (void)leaveSession {}
- (void)startSharingWithCompletionHandler:(void (^)(void))h { if (h) h(); }
- (void)configureSharePlaySessionWithCompletionHandler:(void (^)(void))h { if (h) h(); }
- (void)assignPlayerRole {}
- (void)sendStartSelectionMessageWithMessage:(StartSelectionMessage *)m {}
- (void)sendEndSelectionMessageWithMessage:(EndSelectionMessage *)m {}
- (void)sendTakeBackMessage {}
@end
