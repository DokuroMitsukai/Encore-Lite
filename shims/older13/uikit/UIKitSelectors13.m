// Instance methods that iOS 14+ UIKit adds to existing classes.
//
// Apps linked against newer SDKs call these directly. iOS 13.1.2 lacks them,
// so the first call raises "unrecognized selector" and aborts the process.
// Real iOS 13.1.2 methods are never overwritten; each selector is installed
// only when class_getInstanceMethod(cls, selector) is NULL.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <string.h>

enum {
    kVoid = 0, kObject = 1, kInteger = 2, kDouble = 3,
    kPoint = 4, kSize = 5, kRect = 6, kInsets = 7,
    kSetObject = 8, kSetInteger = 9, kGetObject = 10, kGetInteger = 11,
    kBoolean = 12, kSetBool = 13, kGetBool = 14,
    kSetDouble = 15, kGetDouble = 16,
};

typedef struct { const char *className, *selector, *getter; int kind; } StandIn;

static const StandIn kGenerated13[] = {
#include "UIKitSelectorTable13.inc"
};

static const char kShowsExpansionKey = 0;

static BOOL encoreShowsExpansion(id self, SEL _cmd) {
    return [objc_getAssociatedObject(self, &kShowsExpansionKey) boolValue];
}

static void encoreSetShowsExpansion(id self, SEL _cmd, BOOL value) {
    objc_setAssociatedObject(self, &kShowsExpansionKey, @(value), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void encoreNothing(id self, SEL _cmd) {}

static CGPoint encoreAnchorPoint(UIView *self, SEL _cmd) {
    return self.layer.anchorPoint;
}

static void encoreSetAnchorPoint(UIView *self, SEL _cmd, CGPoint point) {
    self.layer.anchorPoint = point;
}

static void encoreUpdateSupportedOrientations(UIViewController *self, SEL _cmd) {
    dispatch_async(dispatch_get_main_queue(), ^{
        [UIViewController attemptRotationToDeviceOrientation];
    });
}

static id encoreActivePresentationController(UIViewController *self, SEL _cmd) {
    return (self.presentingViewController || self.isBeingPresented) ? self.presentationController : nil;
}

static void encorePerformPrimaryAction(id self, SEL _cmd) {
    UIControl *control = (UIControl *)self;
    if (control.enabled) [control sendActionsForControlEvents:UIControlEventPrimaryActionTriggered];
}

static CGFloat encoreOneFloat(id self, SEL _cmd) { return 1.0; }
static NSInteger encoreZeroInt(id self, SEL _cmd) { return 0; }
static id encoreNilObj(id self, SEL _cmd) { return nil; }
static id encoreSelf(id self, SEL _cmd) { return self; }

static void encorePrepareDisplay(id self, SEL _cmd, void (^done)(UIImage *)) {
    if (done) {
        UIImage *img = (UIImage *)self;
        dispatch_async(dispatch_get_main_queue(), ^{ done(img); });
    }
}

static id encorePrepareThumbnail(id self, SEL _cmd, CGSize size) {
    (void)size;
    return self;
}

static void encorePrepareThumbnailAsync(id self, SEL _cmd, CGSize size, void (^done)(UIImage *)) {
    (void)size;
    if (done) {
        UIImage *img = (UIImage *)self;
        dispatch_async(dispatch_get_main_queue(), ^{ done(img); });
    }
}

static id encoreSourceItem(UIPopoverPresentationController *self, SEL _cmd) {
    return self.barButtonItem ?: (id)self.sourceView;
}

static void encoreSetSourceItem(UIPopoverPresentationController *self, SEL _cmd, id item) {
    if ([item isKindOfClass:UIBarButtonItem.class]) {
        self.barButtonItem = item;
    } else if ([item isKindOfClass:UIView.class]) {
        self.sourceView = item;
        self.sourceRect = ((UIView *)item).bounds;
    } else if (!item) {
        self.barButtonItem = nil;
        self.sourceView = nil;
    }
}

static id encoreNoTraitObject(id self, SEL _cmd, id trait) { (void)trait; return nil; }
static NSInteger encoreNoTraitInteger(id self, SEL _cmd, id trait) { (void)trait; return 0; }
static CGFloat encoreNoTraitFloat(id self, SEL _cmd, id trait) { (void)trait; return 0; }

@interface EncoreSymbolCompletion13 : NSObject
@property (nonatomic, weak) id sender;
@property (nonatomic, strong) id effect, contentTransition;
@end
@implementation EncoreSymbolCompletion13
- (BOOL)isFinished { return NO; }
@end

static void completeSymbol13(id sender, id effect, id transition, void (^done)(id)) {
    if (!done) return;
    EncoreSymbolCompletion13 *context = [EncoreSymbolCompletion13 new];
    context.sender = sender;
    context.effect = effect;
    context.contentTransition = transition;
    dispatch_async(dispatch_get_main_queue(), ^{ done(context); });
}

static void symbolEffect13(id self, SEL cmd, id effect, id options, BOOL animated, void (^done)(id)) {
    (void)cmd; (void)options; (void)animated;
    completeSymbol13(self, effect, nil, done);
}

static void symbolImage13(id self, SEL cmd, id image, id transition) {
    (void)cmd; (void)transition;
    if ([self respondsToSelector:@selector(setImage:)]) {
        ((void (*)(id, SEL, id))objc_msgSend)(self, @selector(setImage:), image);
    }
}

static void symbolImageOptions13(id self, SEL cmd, id image, id transition, id options) {
    (void)options;
    symbolImage13(self, cmd, image, transition);
}

static void symbolImageCompletion13(id self, SEL cmd, id image, id transition, id options, void (^done)(id)) {
    (void)options;
    symbolImage13(self, cmd, image, transition);
    completeSymbol13(self, nil, transition, done);
}

static void checkGrammar13(id self, SEL cmd, NSString *text, NSRange range, BOOL wait, void (^done)(NSArray *)) {
    (void)self; (void)cmd; (void)text; (void)range; (void)wait;
    if (done) dispatch_async(dispatch_get_main_queue(), ^{ done(@[]); });
}

static IMP implementation13(const StandIn *entry) {
    const void *key = sel_registerName(entry->getter);
    switch (entry->kind) {
        case kVoid: return imp_implementationWithBlock(^(id self) { (void)self; });
        case kObject: return imp_implementationWithBlock(^id(id self) { (void)self; return nil; });
        case kInteger: return imp_implementationWithBlock(^NSInteger(id self) { (void)self; return 0; });
        case kDouble: return imp_implementationWithBlock(^CGFloat(id self) { (void)self; return 0; });
        case kPoint: return imp_implementationWithBlock(^CGPoint(id self) { (void)self; return CGPointZero; });
        case kSize: return imp_implementationWithBlock(^CGSize(id self) { (void)self; return CGSizeZero; });
        case kRect: return imp_implementationWithBlock(^CGRect(id self) { (void)self; return CGRectZero; });
        case kInsets: return imp_implementationWithBlock(^UIEdgeInsets(id self) { (void)self; return UIEdgeInsetsZero; });
        case kSetObject:
            return imp_implementationWithBlock(^(id self, id value) {
                objc_setAssociatedObject(self, key, value, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            });
        case kSetInteger:
            return imp_implementationWithBlock(^(id self, NSInteger value) {
                objc_setAssociatedObject(self, key, @(value), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            });
        case kGetObject:
            return imp_implementationWithBlock(^id(id self) { return objc_getAssociatedObject(self, key); });
        case kGetInteger:
            return imp_implementationWithBlock(^NSInteger(id self) {
                return [objc_getAssociatedObject(self, key) integerValue];
            });
        case kBoolean: return imp_implementationWithBlock(^BOOL(id self) { (void)self; return NO; });
        case kSetBool:
            return imp_implementationWithBlock(^(id self, BOOL value) {
                objc_setAssociatedObject(self, key, @(value), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            });
        case kGetBool:
            return imp_implementationWithBlock(^BOOL(id self) {
                return [objc_getAssociatedObject(self, key) boolValue];
            });
        case kSetDouble:
            return imp_implementationWithBlock(^(id self, double value) {
                objc_setAssociatedObject(self, key, @(value), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            });
        case kGetDouble:
            return imp_implementationWithBlock(^double(id self) {
                return [objc_getAssociatedObject(self, key) doubleValue];
            });
    }
    return NULL;
}

static const char *typeEncoding13(int kind) {
    switch (kind) {
        case kVoid: return "v@:";
        case kSetObject: return "v@:@";
        case kSetInteger: return "v@:q";
        case kSetBool: return "v@:B";
        case kSetDouble: return "v@:d";
        case kBoolean: case kGetBool: return "B@:";
        case kObject: case kGetObject: return "@@:";
        case kInteger: case kGetInteger: return "q@:";
        case kDouble: case kGetDouble: return "d@:";
        case kPoint: return "{CGPoint=dd}@:";
        case kSize: return "{CGSize=dd}@:";
        case kRect: return "{CGRect={CGPoint=dd}{CGSize=dd}}@:";
        case kInsets: return "{UIEdgeInsets=dddd}@:";
    }
    return "v@:";
}

static void addIfMissing(const char *className, const char *selector, IMP imp, const char *types) {
    Class cls = objc_getClass(className);
    SEL sel = sel_registerName(selector);
    if (cls && !class_getInstanceMethod(cls, sel)) {
        class_addMethod(cls, sel, imp, types);
    }
}

__attribute__((constructor))
static void installMissingUIKitSelectors13(void) {
    addIfMissing("UITraitCollection", "objectForTrait:", (IMP)encoreNoTraitObject, "@@:@");
    addIfMissing("UITraitCollection", "valueForNSIntegerTrait:", (IMP)encoreNoTraitInteger, "q@:@");
    addIfMissing("UITraitCollection", "valueForCGFloatTrait:", (IMP)encoreNoTraitFloat, "d@:@");

    struct { const char *className, *selector; IMP imp; const char *types; } explicitOnes[] = {
        {"UILabel", "showsExpansionTextWhenTruncated", (IMP)encoreShowsExpansion, "B@:"},
        {"UILabel", "setShowsExpansionTextWhenTruncated:", (IMP)encoreSetShowsExpansion, "v@:B"},
        {"UIView", "anchorPoint", (IMP)encoreAnchorPoint, "{CGPoint=dd}@:"},
        {"UIView", "setAnchorPoint:", (IMP)encoreSetAnchorPoint, "v@:{CGPoint=dd}"},
        {"UIView", "updateTraitsIfNeeded", (IMP)encoreNothing, "v@:"},
        {"UIViewController", "updateTraitsIfNeeded", (IMP)encoreNothing, "v@:"},
        {"UIViewController", "setNeedsUpdateOfSupportedInterfaceOrientations", (IMP)encoreUpdateSupportedOrientations, "v@:"},
        {"UIViewController", "activePresentationController", (IMP)encoreActivePresentationController, "@@:"},
        {"UIControl", "performPrimaryAction", (IMP)encorePerformPrimaryAction, "v@:"},
        {"UIScreen", "potentialEDRHeadroom", (IMP)encoreOneFloat, "d@:"},
        {"UIScreen", "currentEDRHeadroom", (IMP)encoreOneFloat, "d@:"},
        {"UIScreen", "referenceDisplayModeStatus", (IMP)encoreZeroInt, "q@:"},
        {"UIImage", "imageByPreparingForDisplay", (IMP)encoreSelf, "@@:"},
        {"UIImage", "prepareForDisplayWithCompletionHandler:", (IMP)encorePrepareDisplay, "v@:@?"},
        {"UIImage", "imageByPreparingThumbnailOfSize:", (IMP)encorePrepareThumbnail, "@@:{CGSize=dd}"},
        {"UIImage", "prepareThumbnailOfSize:completionHandler:", (IMP)encorePrepareThumbnailAsync, "v@:{CGSize=dd}@?"},
        {"UIImage", "animationRepeatCount", (IMP)encoreZeroInt, "q@:"},
        {"UITextView", "textLayoutManager", (IMP)encoreNilObj, "@@:"},
        {"UIImageView", "addSymbolEffect:options:animated:completion:", (IMP)symbolEffect13, "v@:@@B@?"},
        {"UIImageView", "removeSymbolEffectOfType:options:animated:completion:", (IMP)symbolEffect13, "v@:@@B@?"},
        {"UIImageView", "setSymbolImage:withContentTransition:", (IMP)symbolImage13, "v@:@@"},
        {"UIImageView", "setSymbolImage:withContentTransition:options:", (IMP)symbolImageOptions13, "v@:@@@"},
        {"UIImageView", "setSymbolImage:withContentTransition:options:completion:", (IMP)symbolImageCompletion13, "v@:@@@@?"},
        {"UIBarButtonItem", "setSymbolImage:withContentTransition:", (IMP)symbolImage13, "v@:@@"},
        {"UIBarButtonItem", "setSymbolImage:withContentTransition:options:", (IMP)symbolImageOptions13, "v@:@@@"},
        {"UIBarButtonItem", "setSymbolImage:withContentTransition:options:completion:", (IMP)symbolImageCompletion13, "v@:@@@@?"},
        {"UITextChecker", "requestGrammarCheckingOfString:range:waitForAllResults:completionHandler:", (IMP)checkGrammar13, "v@:@{_NSRange=QQ}B@?"},
        {"UIPopoverPresentationController", "sourceItem", (IMP)encoreSourceItem, "@@:"},
        {"UIPopoverPresentationController", "setSourceItem:", (IMP)encoreSetSourceItem, "v@:@"},
    };
    for (size_t i = 0; i < sizeof(explicitOnes) / sizeof(*explicitOnes); i++) {
        addIfMissing(explicitOnes[i].className, explicitOnes[i].selector,
                     explicitOnes[i].imp, explicitOnes[i].types);
    }

    for (size_t i = 0; i < sizeof(kGenerated13) / sizeof(*kGenerated13); i++) {
        const StandIn *entry = &kGenerated13[i];
        if (!strcmp(entry->selector, "activateSceneSessionForRequest:errorHandler:")) continue;
        Class cls = objc_getClass(entry->className);
        SEL selector = sel_registerName(entry->selector);
        if (!cls || class_getInstanceMethod(cls, selector)) continue;
        IMP imp = implementation13(entry);
        if (imp) class_addMethod(cls, selector, imp, typeEncoding13(entry->kind));
    }
}
