include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = DichHTPNFull DichHTPNArea DichHTPNLive

DichHTPNFull_FILES = Full.m
DichHTPNArea_FILES = Area.m
DichHTPNLive_FILES = Live.m
DichHTPNFull_RESOURCE_DIRS = ResFull
DichHTPNArea_RESOURCE_DIRS = ResArea
DichHTPNLive_RESOURCE_DIRS = ResLive

$(foreach b,$(BUNDLE_NAME),$(eval $(b)_CFLAGS = -fobjc-arc)$(eval $(b)_FRAMEWORKS = UIKit)$(eval $(b)_PRIVATE_FRAMEWORKS = ControlCenterUIKit)$(eval $(b)_INSTALL_PATH = /Library/ControlCenter/Bundles))

include $(THEOS_MAKE_PATH)/bundle.mk
