// SPDX-License-Identifier: GPL-3.0-only
/*
 *  Prism Launcher - Minecraft Launcher
 *
 *  This program is free software: you can redistribute it and/or modify
 *  it under the terms of the GNU General Public License as published by
 *  the Free Software Foundation, version 3.
 *
 *  This program is distributed in the hope that it will be useful,
 *  but WITHOUT ANY WARRANTY; without even the implied warranty of
 *  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 *  GNU General Public License for more details.
 *
 *  You should have received a copy of the GNU General Public License
 *  along with this program.  If not, see <https://www.gnu.org/licenses/>.
 */

// The contract between the Qt side (GlassShell.mm) and the native side (GlassShell.swift).
// Qt pushes plain state in, the native views report what the user did.

#pragma once

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

/// A snapshot of a QAction.
@interface PLAction : NSObject
@property(copy) NSString* identifier;
@property(copy) NSString* title;
@property(copy) NSString* toolTip;
@property BOOL enabled;
@property BOOL visible;
@property BOOL checked;
@end

/// A page in the sidebar.
@interface PLPage : NSObject
@property(copy) NSString* title;
@property(strong) NSImage* image;
@property NSInteger row;
@end

NS_SWIFT_UI_ACTOR
@protocol PLShell <NSObject>
@property(copy, nullable) void (^onAction)(NSString* identifier);
@property(copy, nullable) NSMenu* _Nullable (^menuProvider)(NSString* identifier);
/// Reports the width of the glass pane, including while it animates.
@property(copy, nullable) void (^onPaneWidth)(CGFloat width);
- (void)attachToWindow:(NSWindow*)window inView:(NSView*)view;
- (void)setAccent:(NSColor*)accent background:(NSColor*)background;
- (void)updateAction:(PLAction*)action;
- (void)setPaneVisible:(BOOL)visible animated:(BOOL)animated;
@end

/// The main window: toolbar, instance inspector and account button.
NS_SWIFT_UI_ACTOR
@protocol PLHomeShell <PLShell>
- (void)setInstanceName:(NSString*)name icon:(nullable NSImage*)icon selected:(BOOL)selected running:(BOOL)running;
- (void)setDetails:(NSArray<NSString*>*)details;
- (void)setAccountName:(NSString*)name portrait:(nullable NSImage*)portrait;
@end

/// Windows made of pages: a sidebar, the page title and optional toolbar actions.
NS_SWIFT_UI_ACTOR
@protocol PLSidebarShell <PLShell>
@property(copy, nullable) void (^onSelect)(NSInteger row);
- (void)setPages:(NSArray<PLPage*>*)pages;
- (void)selectRow:(NSInteger)row;
- (void)setTitle:(NSString*)title subtitle:(NSString*)subtitle;
/// Identifiers in display order. An empty string starts a new glass group.
- (void)setToolbarActions:(NSArray<NSString*>*)identifiers;
@end

/// Images shared by both sides, looked up by Prism's icon theme names.
NS_SWIFT_UI_ACTOR
@interface PLImages : NSObject
+ (NSImage*)glyphNamed:(NSString*)name size:(CGFloat)size;
@end

NS_ASSUME_NONNULL_END
