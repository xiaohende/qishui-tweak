export THEOS_PACKAGE_SCHEME = rootless

ARCHS = arm64 arm64e
TARGET = iphone:clang:latest:15.0
INSTALL_TARGET_PROCESSES = Luna

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = QishuiAdSkip
QishuiAdSkip_FILES = Tweak.x
QishuiAdSkip_CFLAGS = -fobjc-arc -Wno-deprecated-declarations
QishuiAdSkip_FRAMEWORKS = UIKit Foundation

include $(THEOS)/makefiles/tweak.mk
