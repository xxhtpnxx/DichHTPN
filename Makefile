export ARCHS = arm64 arm64e
export TARGET = iphone:clang:16.5:15.0
export THEOS_PACKAGE_SCHEME ?= rootless
INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = DichHTPN
DichHTPN_FILES = $(wildcard Sources/*.m) Sources/DHLayout.c
DichHTPN_CFLAGS = -fobjc-arc -ISources
DichHTPN_FRAMEWORKS = UIKit CoreGraphics Vision
include $(THEOS_MAKE_PATH)/tweak.mk

SUBPROJECTS += Modules Prefs
include $(THEOS_MAKE_PATH)/aggregate.mk
