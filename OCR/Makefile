# Chỉ arm64: chương trình chạy riêng bản arm64e không phải máy jailbreak nào cũng mở được.
ARCHS = arm64
include $(THEOS)/makefiles/common.mk

TOOL_NAME = dichhtpn-ocr
dichhtpn-ocr_FILES = main.m
dichhtpn-ocr_CFLAGS = -fobjc-arc
dichhtpn-ocr_FRAMEWORKS = Foundation CoreGraphics IOSurface Vision
dichhtpn-ocr_CODESIGN_FLAGS = -Sentitlements.plist
dichhtpn-ocr_INSTALL_PATH = /usr/libexec

include $(THEOS_MAKE_PATH)/tool.mk
