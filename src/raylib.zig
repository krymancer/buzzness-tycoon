//! The game's view of raylib.
//!
//! Optimized arm64 builds could hand C the wrong channels for a `Color` picked
//! by an if/else, because Zig 0.16 widens the 4-byte struct for its register.
//! HUD panels lost their backing on Apple Silicon while Debug and x86 builds
//! were fine. A u32 uses the same register on every target we ship, without
//! the ambiguity, so colours cross into C as integers here.
//!
//! build.zig maps `@import("raylib")` to this file. Add new raylib symbols
//! below; anything that takes a Color needs its own extern.
const rl = @import("raylib_zig");

pub const AudioStream = rl.AudioStream;
pub const Camera2D = rl.Camera2D;
pub const Color = rl.Color;
pub const Font = rl.Font;
pub const GamepadAxis = rl.GamepadAxis;
pub const GamepadButton = rl.GamepadButton;
pub const Image = rl.Image;
pub const KeyboardKey = rl.KeyboardKey;
pub const MouseButton = rl.MouseButton;
pub const Rectangle = rl.Rectangle;
pub const RenderTexture2D = rl.RenderTexture2D;
pub const Sound = rl.Sound;
pub const Texture = rl.Texture;
pub const Texture2D = rl.Texture2D;
pub const Vector2 = rl.Vector2;
pub const Wave = rl.Wave;
pub const beginDrawing = rl.beginDrawing;
pub const beginMode2D = rl.beginMode2D;
pub const beginScissorMode = rl.beginScissorMode;
pub const beginTextureMode = rl.beginTextureMode;
pub const checkCollisionPointCircle = rl.checkCollisionPointCircle;
pub const checkCollisionPointRec = rl.checkCollisionPointRec;
pub const clearWindowState = rl.clearWindowState;
pub const closeAudioDevice = rl.closeAudioDevice;
pub const closeWindow = rl.closeWindow;
pub const drawFPS = rl.drawFPS;
pub const endDrawing = rl.endDrawing;
pub const endMode2D = rl.endMode2D;
pub const endScissorMode = rl.endScissorMode;
pub const endTextureMode = rl.endTextureMode;
pub const getCurrentMonitor = rl.getCurrentMonitor;
pub const getFPS = rl.getFPS;
pub const getFrameTime = rl.getFrameTime;
pub const getGamepadAxisMovement = rl.getGamepadAxisMovement;
pub const getImageColor = rl.getImageColor;
pub const getMonitorHeight = rl.getMonitorHeight;
pub const getMonitorPosition = rl.getMonitorPosition;
pub const getMonitorRefreshRate = rl.getMonitorRefreshRate;
pub const getMonitorWidth = rl.getMonitorWidth;
pub const getMouseDelta = rl.getMouseDelta;
pub const getMousePosition = rl.getMousePosition;
pub const getMouseWheelMove = rl.getMouseWheelMove;
pub const getMouseWheelMoveV = rl.getMouseWheelMoveV;
pub const getRandomValue = rl.getRandomValue;
pub const getRenderHeight = rl.getRenderHeight;
pub const getRenderWidth = rl.getRenderWidth;
pub const getScreenHeight = rl.getScreenHeight;
pub const getScreenWidth = rl.getScreenWidth;
pub const getTime = rl.getTime;
pub const getWindowPosition = rl.getWindowPosition;
pub const hideCursor = rl.hideCursor;
pub const initAudioDevice = rl.initAudioDevice;
pub const initWindow = rl.initWindow;
pub const isAudioDeviceReady = rl.isAudioDeviceReady;
pub const isAudioStreamPlaying = rl.isAudioStreamPlaying;
pub const isGamepadAvailable = rl.isGamepadAvailable;
pub const isGamepadButtonDown = rl.isGamepadButtonDown;
pub const isGamepadButtonPressed = rl.isGamepadButtonPressed;
pub const isGamepadButtonReleased = rl.isGamepadButtonReleased;
pub const isKeyDown = rl.isKeyDown;
pub const isKeyPressed = rl.isKeyPressed;
pub const isMouseButtonDown = rl.isMouseButtonDown;
pub const isMouseButtonPressed = rl.isMouseButtonPressed;
pub const isMouseButtonReleased = rl.isMouseButtonReleased;
pub const isSoundPlaying = rl.isSoundPlaying;
pub const isWindowFocused = rl.isWindowFocused;
pub const isWindowReady = rl.isWindowReady;
pub const loadAudioStream = rl.loadAudioStream;
pub const loadFontFromMemory = rl.loadFontFromMemory;
pub const loadImageColors = rl.loadImageColors;
pub const loadImageFromMemory = rl.loadImageFromMemory;
pub const loadRenderTexture = rl.loadRenderTexture;
pub const loadSoundFromWave = rl.loadSoundFromWave;
pub const loadTextureFromImage = rl.loadTextureFromImage;
pub const math = rl.math;
pub const measureText = rl.measureText;
pub const measureTextEx = rl.measureTextEx;
pub const openURL = rl.openURL;
pub const playAudioStream = rl.playAudioStream;
pub const playSound = rl.playSound;
pub const setAudioStreamCallback = rl.setAudioStreamCallback;
pub const setAudioStreamVolume = rl.setAudioStreamVolume;
pub const setConfigFlags = rl.setConfigFlags;
pub const setExitKey = rl.setExitKey;
pub const setMasterVolume = rl.setMasterVolume;
pub const setMouseScale = rl.setMouseScale;
pub const setRandomSeed = rl.setRandomSeed;
pub const setSoundPitch = rl.setSoundPitch;
pub const setSoundVolume = rl.setSoundVolume;
pub const setTargetFPS = rl.setTargetFPS;
pub const setTextureFilter = rl.setTextureFilter;
pub const setTraceLogLevel = rl.setTraceLogLevel;
pub const setWindowFocused = rl.setWindowFocused;
pub const setWindowIcon = rl.setWindowIcon;
pub const setWindowPosition = rl.setWindowPosition;
pub const setWindowSize = rl.setWindowSize;
pub const setWindowState = rl.setWindowState;
pub const stopSound = rl.stopSound;
pub const takeScreenshot = rl.takeScreenshot;
pub const textFormat = rl.textFormat;
pub const toggleFullscreen = rl.toggleFullscreen;
pub const unloadAudioStream = rl.unloadAudioStream;
pub const unloadFont = rl.unloadFont;
pub const unloadImage = rl.unloadImage;
pub const unloadImageColors = rl.unloadImageColors;
pub const unloadRenderTexture = rl.unloadRenderTexture;
pub const unloadSound = rl.unloadSound;
pub const unloadTexture = rl.unloadTexture;
pub const updateTexture = rl.updateTexture;
pub const windowShouldClose = rl.windowShouldClose;

inline fn raw(color: Color) u32 {
    return @bitCast(color);
}

const c = struct {
    extern "c" fn ClearBackground(color: u32) void;
    extern "c" fn DrawCircle(centerX: c_int, centerY: c_int, radius: f32, color: u32) void;
    extern "c" fn DrawCircleGradient(center: rl.Vector2, radius: f32, inner: u32, outer: u32) void;
    extern "c" fn DrawCircleV(center: rl.Vector2, radius: f32, color: u32) void;
    extern "c" fn DrawEllipse(centerX: c_int, centerY: c_int, radiusH: f32, radiusV: f32, color: u32) void;
    extern "c" fn DrawLineEx(startPos: rl.Vector2, endPos: rl.Vector2, thick: f32, color: u32) void;
    extern "c" fn DrawPoly(center: rl.Vector2, sides: c_int, radius: f32, rotation: f32, color: u32) void;
    extern "c" fn DrawRectangle(posX: c_int, posY: c_int, width: c_int, height: c_int, color: u32) void;
    extern "c" fn DrawRectangleGradientV(posX: c_int, posY: c_int, width: c_int, height: c_int, top: u32, bottom: u32) void;
    extern "c" fn DrawRectangleLinesEx(rec: rl.Rectangle, lineThick: f32, color: u32) void;
    extern "c" fn DrawRectanglePro(rec: rl.Rectangle, origin: rl.Vector2, rotation: f32, color: u32) void;
    extern "c" fn DrawRectangleRec(rec: rl.Rectangle, color: u32) void;
    extern "c" fn DrawRectangleRounded(rec: rl.Rectangle, roundness: f32, segments: c_int, color: u32) void;
    extern "c" fn DrawRectangleRoundedLines(rec: rl.Rectangle, roundness: f32, segments: c_int, color: u32) void;
    extern "c" fn DrawRectangleRoundedLinesEx(rec: rl.Rectangle, roundness: f32, segments: c_int, lineThick: f32, color: u32) void;
    extern "c" fn DrawRing(center: rl.Vector2, innerRadius: f32, outerRadius: f32, startAngle: f32, endAngle: f32, segments: c_int, color: u32) void;
    extern "c" fn DrawText(text: [*c]const u8, posX: c_int, posY: c_int, fontSize: c_int, color: u32) void;
    extern "c" fn DrawTextEx(font: rl.Font, text: [*c]const u8, position: rl.Vector2, fontSize: f32, spacing: f32, tint: u32) void;
    extern "c" fn DrawTextureEx(texture: rl.Texture2D, position: rl.Vector2, rotation: f32, scale: f32, tint: u32) void;
    extern "c" fn DrawTexturePro(texture: rl.Texture2D, source: rl.Rectangle, dest: rl.Rectangle, origin: rl.Vector2, rotation: f32, tint: u32) void;
    extern "c" fn DrawTriangle(v1: rl.Vector2, v2: rl.Vector2, v3: rl.Vector2, color: u32) void;
    extern "c" fn DrawTriangleLines(v1: rl.Vector2, v2: rl.Vector2, v3: rl.Vector2, color: u32) void;
    extern "c" fn GenImageColor(width: c_int, height: c_int, color: u32) rl.Image;
    extern "c" fn GenImageGradientRadial(width: c_int, height: c_int, density: f32, inner: u32, outer: u32) rl.Image;
    extern "c" fn ImageDraw(dst: [*c]rl.Image, src: rl.Image, srcRec: rl.Rectangle, dstRec: rl.Rectangle, tint: u32) void;
    extern "c" fn ImageDrawPixel(dst: [*c]rl.Image, posX: c_int, posY: c_int, color: u32) void;
};

pub fn clearBackground(color: Color) void {
    c.ClearBackground(raw(color));
}

pub fn drawCircle(centerX: i32, centerY: i32, radius: f32, color: Color) void {
    c.DrawCircle(@as(c_int, centerX), @as(c_int, centerY), radius, raw(color));
}

pub fn drawCircleGradient(center: Vector2, radius: f32, inner: Color, outer: Color) void {
    c.DrawCircleGradient(center, radius, raw(inner), raw(outer));
}

pub fn drawCircleV(center: Vector2, radius: f32, color: Color) void {
    c.DrawCircleV(center, radius, raw(color));
}

pub fn drawEllipse(centerX: i32, centerY: i32, radiusH: f32, radiusV: f32, color: Color) void {
    c.DrawEllipse(@as(c_int, centerX), @as(c_int, centerY), radiusH, radiusV, raw(color));
}

pub fn drawLineEx(startPos: Vector2, endPos: Vector2, thick: f32, color: Color) void {
    c.DrawLineEx(startPos, endPos, thick, raw(color));
}

pub fn drawPoly(center: Vector2, sides: i32, radius: f32, rotation: f32, color: Color) void {
    c.DrawPoly(center, @as(c_int, sides), radius, rotation, raw(color));
}

pub fn drawRectangle(posX: i32, posY: i32, width: i32, height: i32, color: Color) void {
    c.DrawRectangle(@as(c_int, posX), @as(c_int, posY), @as(c_int, width), @as(c_int, height), raw(color));
}

pub fn drawRectangleGradientV(posX: i32, posY: i32, width: i32, height: i32, top: Color, bottom: Color) void {
    c.DrawRectangleGradientV(@as(c_int, posX), @as(c_int, posY), @as(c_int, width), @as(c_int, height), raw(top), raw(bottom));
}

pub fn drawRectangleLinesEx(rec: Rectangle, lineThick: f32, color: Color) void {
    c.DrawRectangleLinesEx(rec, lineThick, raw(color));
}

pub fn drawRectanglePro(rec: Rectangle, origin: Vector2, rotation: f32, color: Color) void {
    c.DrawRectanglePro(rec, origin, rotation, raw(color));
}

pub fn drawRectangleRec(rec: Rectangle, color: Color) void {
    c.DrawRectangleRec(rec, raw(color));
}

pub fn drawRectangleRounded(rec: Rectangle, roundness: f32, segments: i32, color: Color) void {
    c.DrawRectangleRounded(rec, roundness, @as(c_int, segments), raw(color));
}

pub fn drawRectangleRoundedLines(rec: Rectangle, roundness: f32, segments: i32, color: Color) void {
    c.DrawRectangleRoundedLines(rec, roundness, @as(c_int, segments), raw(color));
}

pub fn drawRectangleRoundedLinesEx(rec: Rectangle, roundness: f32, segments: i32, lineThick: f32, color: Color) void {
    c.DrawRectangleRoundedLinesEx(rec, roundness, @as(c_int, segments), lineThick, raw(color));
}

pub fn drawRing(center: Vector2, innerRadius: f32, outerRadius: f32, startAngle: f32, endAngle: f32, segments: i32, color: Color) void {
    c.DrawRing(center, innerRadius, outerRadius, startAngle, endAngle, @as(c_int, segments), raw(color));
}

pub fn drawText(text: [:0]const u8, posX: i32, posY: i32, fontSize: i32, color: Color) void {
    c.DrawText(@as([*c]const u8, @ptrCast(text)), @as(c_int, posX), @as(c_int, posY), @as(c_int, fontSize), raw(color));
}

pub fn drawTextEx(font: Font, text: [:0]const u8, position: Vector2, fontSize: f32, spacing: f32, tint: Color) void {
    c.DrawTextEx(font, @as([*c]const u8, @ptrCast(text)), position, fontSize, spacing, raw(tint));
}

pub fn drawTextureEx(texture: Texture2D, position: Vector2, rotation: f32, scale: f32, tint: Color) void {
    c.DrawTextureEx(texture, position, rotation, scale, raw(tint));
}

pub fn drawTexturePro(texture: Texture2D, source: Rectangle, dest: Rectangle, origin: Vector2, rotation: f32, tint: Color) void {
    c.DrawTexturePro(texture, source, dest, origin, rotation, raw(tint));
}

pub fn drawTriangle(v1: Vector2, v2: Vector2, v3: Vector2, color: Color) void {
    c.DrawTriangle(v1, v2, v3, raw(color));
}

pub fn drawTriangleLines(v1: Vector2, v2: Vector2, v3: Vector2, color: Color) void {
    c.DrawTriangleLines(v1, v2, v3, raw(color));
}

pub fn genImageColor(width: i32, height: i32, color: Color) Image {
    return c.GenImageColor(@as(c_int, width), @as(c_int, height), raw(color));
}

pub fn genImageGradientRadial(width: i32, height: i32, density: f32, inner: Color, outer: Color) Image {
    return c.GenImageGradientRadial(@as(c_int, width), @as(c_int, height), density, raw(inner), raw(outer));
}

pub fn imageDraw(dst: *Image, src: Image, srcRec: Rectangle, dstRec: Rectangle, tint: Color) void {
    c.ImageDraw(@as([*c]Image, @ptrCast(dst)), src, srcRec, dstRec, raw(tint));
}

pub fn imageDrawPixel(dst: *Image, posX: i32, posY: i32, color: Color) void {
    c.ImageDrawPixel(@as([*c]Image, @ptrCast(dst)), @as(c_int, posX), @as(c_int, posY), raw(color));
}
