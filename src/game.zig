const rl = @import("raylib");
const queens = @import("queens.zig");
const std = @import("std");

const garden_tools = @import("garden_tools.zig");
const meadow_plan = @import("meadow_plan.zig");
const patterns = @import("patterns.zig");
const adjacency = @import("adjacency.zig");
const meadow_overlay = @import("ui/meadow_overlay.zig");

const Grid = @import("grid.zig").Grid;
const grid_mod = @import("grid.zig");
const Textures = @import("textures.zig").Textures;
const Flowers = @import("textures.zig").Flowers;
const assets = @import("assets.zig");
const theme = @import("theme.zig");
const actions = @import("actions.zig");

const Resources = @import("resources.zig").Resources;
const ui = @import("ui.zig");
const Metrics = @import("metrics.zig").Metrics;
const spawners = @import("spawners.zig");
const floating_text = @import("floating_text.zig");
const upgrade_tree = @import("upgrade_tree.zig");
const labs = @import("labs.zig");
const prestige_mod = @import("prestige.zig");
const golden = @import("golden_flower.zig");
const guests = @import("guests.zig");
const guest_art = @import("guest_art.zig");
const soft = @import("soft.zig");
const almanac = @import("almanac.zig");
const seasonal = @import("season_art.zig");
const newspaper = @import("ui/newspaper.zig");
const weather = @import("weather.zig");
const Sky = @import("sky.zig").Sky;
const Ambient = @import("ambient.zig").Ambient;
const clock = @import("clock.zig");
const perf = @import("perf.zig");
const Audio = @import("audio.zig").Audio;
const text = @import("text.zig");
const format = @import("format.zig");
const locale = @import("localization.zig");
const save = @import("save.zig");
const utils = @import("utils.zig");
const ui_scale = @import("ui_scale.zig");
const settings = @import("settings.zig");
const input = @import("input.zig");
const handbook = @import("handbook.zig");
const lesson = @import("lesson.zig");
const compact = @import("ui/compact_hud.zig");
const handbook_view = @import("ui/handbook_view.zig");
const widgets = @import("ui/widgets.zig");
const achievements = @import("achievements.zig");
const steam = @import("steam.zig");
const build_options = @import("build_options");

const World = @import("ecs/world.zig").World;
const components = @import("ecs/components.zig");

const lifespan_system = @import("ecs/systems/lifespan_system.zig");
const flower_growth_system = @import("ecs/systems/flower_growth_system.zig");
const bee_ai_system = @import("ecs/systems/bee_ai_system.zig");
const bees_mod = @import("bees.zig");
const flower_spawning_system = @import("ecs/systems/flower_spawning_system.zig");
const render_system = @import("ecs/systems/render_system.zig");

pub const GameState = enum {
    title_screen,
    playing,
};

comptime {
    std.debug.assert(prestige_mod.SHOP_ITEM_COUNT <= save.MAX_SHOP_ITEMS);
}

pub const Game = struct {
    const INITIAL_GRID_WIDTH = 17;
    const INITIAL_GRID_HEIGHT = 17;
    const FLOWER_SPAWN_CHANCE = 30;
    const PRESTIGE_FLASH_TIME: f32 = 1.1;
    /// Seconds of play between background autosaves.
    const AUTOSAVE_INTERVAL: f32 = 10.0;
    /// How far outside the meadow (in tiles) saved bee cells may sit; bees
    /// that wandered further are folded back to this rim on save/load.
    const BEE_CELL_MARGIN: i32 = 8;

    width: f32,
    height: f32,

    gridWidth: usize,
    gridHeight: usize,

    windowIcon: rl.Image,

    textures: Textures,
    grid: Grid,
    sky: Sky,
    ambient: Ambient,
    audio: Audio,

    world: World,

    resources: Resources,
    hud: ui.Hud,

    cameraOffset: rl.Vector2,
    captureCamera: ?rl.Vector2 = null,
    captureFollowGuest: bool = false,
    isDragging: bool,
    lastMousePos: rl.Vector2,

    cachedBeeCount: usize,
    cachedBeeTypeCounts: [4]usize,
    cachedFlowerCount: usize,
    calendar: almanac.State = .{},
    guests: guests.State = .{},
    /// The pointer rests on a guest, and whether they still want a hello.
    guestHovered: bool = false,
    guestNoticed: bool = false,
    paper: ?newspaper.Page = null,
    cinematic: bool = false,
    inspecting: bool = false,
    inspectedSlot: usize = 0,
    tour: @import("cinema.zig").Tour = .{},
    focusPaper: bool = true,
    wasWet: bool = false,
    waitForWorldRelease: bool = false,
    broadcast: @import("bee_tv.zig").State = .{},
    cachedHoneyFactor: f32,

    metrics: Metrics,

    floatingTexts: floating_text.Manager,
    upgradeTree: upgrade_tree.State,
    showTree: bool,
    showOptions: bool,
    showDiscoveries: bool = false,
    book: handbook.State = .{},
    lesson: lesson.State = .{},
    compactHud: bool = true,
    dock: compact.State = .{},
    unreadDiscovery: bool = false,
    plantMenu: ui.plant_menu.State,
    /// The withered flower Bea is pointing at.
    lessonFlower: ?grid_mod.Tile = null,
    /// The species just found in a pattern, while its card is up.
    newFlower: ?patterns.Found = null,
    newFlowerAge: f32 = 0,
    labs: labs.LabState,
    prestige: prestige_mod.PrestigeState,
    showPrestigeDialog: bool,
    returnToTree: bool = false,
    /// Seconds left on the full-screen ascend flash after a prestige.
    prestigeFlash: f32,

    // Achievements + lifetime stats (profile-level: survive prestige and
    // New Game; mirrored to Steam when connected).
    stats: achievements.Stats,
    achievementTracker: achievements.Tracker,
    achievementToasts: ui.achievement_toast.Manager,
    /// Rules are cheap but the SUPER-flower census walks every flower, so
    /// they run a few times a second rather than every frame.
    achievementTimer: f32,
    harvest: achievements.Harvest = .{},
    harvestSupers: u32 = 0,
    harvestCrew: [4]u32 = @splat(0),
    /// Consecutive clicks on the hive tile (any other click resets it).
    hiveClickStreak: u32,
    hiveBuzzUntil: f64 = 0,
    /// Seconds spent at full storage with no purchase.
    fullStorageSeconds: f32,
    lastSpendCount: u32,
    /// Most bees bought in one click since the last achievement check.
    largestPurchase: u32,

    // Tile popup state
    clickStartPos: rl.Vector2,

    // Pause menu state
    showPauseMenu: bool,
    isPaused: bool,
    shouldExit: bool,

    // Game state
    state: GameState,

    allocator: std.mem.Allocator,
    io: std.Io,
    env: *std.process.Environ.Map,
    /// BT_SHOW_DEBUG / -Dshow_debug, resolved once (was an env lookup per frame).
    showDebug: bool,
    savePath: []u8,
    /// False when savePath holds a save that could not be loaded or moved
    /// aside; writing would destroy it.
    canSave: bool = true,
    /// True when a save was loaded at startup (title shows Continue/New Game).
    hasSavedGame: bool,
    introLeft: f32 = 0,
    firstDelivery: bool = false,
    hoverTile: ?grid_mod.Tile = null,
    hoverSince: f64 = 0,
    collectBox: ?rl.Rectangle = null,
    autosaveTimer: f32,
    saveQueue: @import("save_queue.zig").Queue = .{},

    pub fn init(allocator: std.mem.Allocator, io: std.Io, env: *std.process.Environ.Map) !@This() {
        locale.detectFromEnvironment(env);
        // Seed raylib's RNG from the wall clock (std.crypto.random was removed in 0.16;
        // time is now read through an Io clock).
        const nowTs = std.Io.Clock.now(.real, io);
        // Dev: BT_SEED repeats a run, to compare builds pixel by pixel.
        const seed: u96 = if (env.get("BT_SEED")) |v| std.fmt.parseInt(u96, v, 10) catch 1 else @bitCast(nowTs.nanoseconds);
        rl.setRandomSeed(@truncate(seed));

        // Monitor queries only work once GLFW is up, so open a default-size
        // window first, then size it to the monitor. (Querying before
        // initWindow returns 0 on raylib 6 → an 800x450 fallback window.)
        // Render at native pixel density on high-DPI displays (macOS Retina
        // renders blurry at quarter resolution without this).
        rl.setConfigFlags(.{ .window_highdpi = true });
        rl.initWindow(1280, 720, "Buzzness Tycoon");
        if (!rl.isWindowReady()) return error.WindowInitializationFailed;
        rl.setExitKey(rl.KeyboardKey.null); // Disable default ESC closing the window
        rl.setWindowState(.{ .window_resizable = true });
        // Dev: BT_WINDOWED runs in a plain window (no fullscreen takeover) so
        // the game can be launched/screenshotted without hijacking the desktop.
        // Normal runs apply the saved window mode after the save loads (below).
        const useSavedWindowMode = env.get("BT_WINDOWED") == null;
        if (!useSavedWindowMode) {
            // Dev: BT_W/BT_H override the windowed size (e.g. 1920x1080 for
            // store screenshots); default to the handy 1366x820 work size.
            // When overridden we drop the WM decorations and pin to (0,0) so the
            // window can occupy the full monitor height without a title bar
            // clamping it (needed for pixel-exact 16:9 captures).
            const hasSize = env.get("BT_W") != null or env.get("BT_H") != null;
            const sw = if (env.get("BT_W")) |s| (std.fmt.parseInt(i32, s, 10) catch 1366) else 1366;
            const sh = if (env.get("BT_H")) |s| (std.fmt.parseInt(i32, s, 10) catch 820) else 820;
            if (hasSize) rl.setWindowState(.{ .window_undecorated = true });
            rl.setWindowSize(sw, sh);
            if (hasSize) rl.setWindowPosition(0, 0);
        }
        if (env.get("BT_PHASE")) |p| {
            Sky.phaseOverride = std.fmt.parseFloat(f32, p) catch null;
        }
        if (env.get("BT_DAYLEN")) |d| {
            Sky.dayLengthOverride = std.fmt.parseFloat(f32, d) catch null;
        }
        // Capture mode drives the clock at a fixed 30fps step so a slow PNG
        // dump still yields smooth, real-time-paced video.
        if (env.get("BT_CAPTURE") != null or env.get("BT_SEED") != null) clock.fixedDt = 1.0 / 30.0;
        const windowIcon = try assets.loadImageFromMemory(assets.bee_png);
        rl.setWindowIcon(windowIcon);
        // The game draws its own pointer (input.drawCursor) for mouse and
        // gamepad alike; hide the OS cursor over the window.
        rl.hideCursor();

        // Load the shared UI font (needs the GL context from initWindow).
        text.load();

        // Dev: BT_UI_SCALE pins the UI scale (bypasses auto-fit + preference).
        if (env.get("BT_UI_SCALE")) |s| {
            ui_scale.setOverride(std.fmt.parseFloat(f32, s) catch null);
        }
        ui_scale.refresh();

        const width: f32 = ui_scale.width();
        const height: f32 = ui_scale.height();

        const textures = try Textures.init();
        const grid = try Grid.init(INITIAL_GRID_WIDTH, INITIAL_GRID_HEIGHT, width, height);

        var world = World.init(allocator);

        // Spawn beehive at center
        _ = try spawners.spawnBeehive(&world, &textures, INITIAL_GRID_WIDTH, INITIAL_GRID_HEIGHT);

        // Spawn initial flowers
        for (0..grid.width) |i| {
            for (0..grid.height) |j| {
                // Skip beehive center tile
                if (i == (INITIAL_GRID_WIDTH - 1) / 2 and j == (INITIAL_GRID_HEIGHT - 1) / 2) {
                    continue;
                }

                const shouldHaveFlower = rl.getRandomValue(1, 100) <= FLOWER_SPAWN_CHANCE;
                if (shouldHaveFlower) {
                    _ = try spawners.spawnRandomFlower(&world, &textures, @intCast(i), @intCast(j));
                }
            }
        }

        // Spawn initial bees
        for (0..8) |_| {
            _ = try spawners.spawnBee(&world, &grid);
        }

        golden.reset();
        golden.devSpawnNow = env.get("BT_GOLDEN") != null;
        golden.afterRain = env.get("BT_RAINBOW") != null;
        meadow_plan.reset();
        adjacency.invalidate();
        const savePath = try save.path(allocator, env);
        errdefer allocator.free(savePath);

        var game: @This() = .{
            .allocator = allocator,
            .io = io,
            .windowIcon = windowIcon,

            .textures = textures,
            .grid = grid,
            .sky = Sky.init(),
            .ambient = Ambient.init(),
            .audio = Audio.init(allocator),
            .world = world,

            .resources = Resources.init(),
            .hud = ui.Hud.init(),
            .metrics = Metrics.init(io, env),
            .floatingTexts = floating_text.Manager.init(allocator),
            .upgradeTree = upgrade_tree.State.init(allocator),
            .showTree = env.get("BT_OPEN_TREE") != null,
            // Dev: BT_OPEN_OPTIONS starts with the options panel open. Set it to a
            // tab name (game, sound, display, controls) to pick the tab.
            // BT_PAUSE=1 opens just the pause menu.
            .showOptions = env.get("BT_OPEN_OPTIONS") != null,
            .showDiscoveries = env.get("BT_OPEN_DISCOVERIES") != null,
            // Dev: BT_BRUSH=<flower or eraser> starts with that brush out.
            .plantMenu = blk: {
                var st: ui.plant_menu.State = .{};
                if (env.get("BT_BRUSH")) |v| {
                    if (std.meta.stringToEnum(components.FlowerType, v)) |f| st.pick(.{ .flower = f }) else st.pick(.eraser);
                }
                break :blk st;
            },
            .labs = .{},
            .prestige = .{ .drawSeed = @truncate(seed) },
            // Dev: BT_OPEN_PRESTIGE starts with the prestige panel open.
            .showPrestigeDialog = env.get("BT_OPEN_PRESTIGE") != null,
            .prestigeFlash = 0,

            .stats = .{},
            .achievementTracker = .{},
            .achievementToasts = .{},
            .achievementTimer = 0,
            .hiveClickStreak = 0,
            .fullStorageSeconds = 0,
            .lastSpendCount = 0,
            .largestPurchase = 0,

            .cameraOffset = rl.Vector2.init(0, 0),
            .isDragging = false,
            .lastMousePos = rl.Vector2.init(0, 0),

            .cachedBeeCount = 0,
            .cachedBeeTypeCounts = .{ 0, 0, 0, 0 },
            .cachedFlowerCount = 0,
            .broadcast = if (env.get("BT_CHALLENGE") != null) .{ .remaining = 120, .challenge = .{ .pending = true } } else .{ .remaining = if (env.get("BT_BEE_TV") != null) 0 else 45 },
            .cachedHoneyFactor = 1.0,

            .clickStartPos = rl.Vector2.init(0, 0),

            .showPauseMenu = false,
            .isPaused = false,
            .shouldExit = false,

            .state = if (env.get("BT_AUTOPLAY") != null) .playing else .title_screen,
            .env = env,
            .showDebug = env.get("BT_SHOW_DEBUG") != null or build_options.show_debug,
            .savePath = savePath,
            .hasSavedGame = false,
            .autosaveTimer = 0,

            .width = width,
            .height = height,
            .gridWidth = INITIAL_GRID_WIDTH,
            .gridHeight = INITIAL_GRID_HEIGHT,
        };

        spawners.superFlowersUnlocked = false;
        if (game.loadProgress()) {
            game.hasSavedGame = true;
        } else |err| switch (err) {
            error.FileNotFound => {},
            else => {
                std.debug.print("Could not load save '{s}': {}\n", .{ savePath, err });
                if (save.keepUnreadable(allocator, io, savePath, err)) |kept| {
                    defer allocator.free(kept);
                    std.debug.print("It was kept as '{s}'\n", .{kept});
                } else |keepErr| {
                    game.canSave = false;
                    std.debug.print("It was left in place, so this session will not be saved: {}\n", .{keepErr});
                }
            },
        }
        if (!game.hasSavedGame) game.introLeft = 8;
        if (env.get("BT_LANG") != null) locale.detectFromEnvironment(env);
        if (env.get("BT_OPEN_OPTIONS")) |v| if (std.meta.stringToEnum(@TypeOf(ui.options.tab), v)) |t| {
            ui.options.tab = t;
            game.showPauseMenu = game.state != .title_screen;
        };
        if (env.get("BT_PAUSE") != null and game.state != .title_screen) {
            game.showPauseMenu = true;
            game.isPaused = true;
        }
        if (env.get("BT_STYLE")) |v| if (std.meta.stringToEnum(theme.Style, v)) |s| theme.setStyle(s);
        if (env.get("BT_GUEST")) |v| if (std.meta.stringToEnum(guests.Kind, v)) |k| game.guests.arrive(k, game.gridWidth, game.gridHeight);
        if (env.get("BT_CALENDAR")) |v| game.calendar.seconds = finiteInRange(std.fmt.parseFloat(f32, v) catch 0, 0, 1199, 0);
        if (env.get("BT_QUEENS") != null) {
            game.showPrestigeDialog = true;
            ui.prestige_view.previewCourt();
        }
        if (env.get("BT_EXPANDED") != null) game.compactHud = false;
        if (env.get("BT_SHOP") != null) game.dock.shop = true;
        if (env.get("BT_BOOK")) |v| {
            if (std.meta.stringToEnum(handbook.Page, v)) |page| game.openBook(page);
        }
        if (env.get("BT_PAPER")) |v| game.paper = std.meta.stringToEnum(newspaper.Page, v);
        // Dev: BT_TOUR=<step> opens the guided tour there. ask is the question.
        if (env.get("BT_TOUR")) |v| if (std.meta.stringToEnum(lesson.Step, v)) |step| game.lesson.go(step);
        if (env.get("BT_CINEMA") != null) game.cinematic = true;
        // Capture-only pointer in logical pixels, without moving the OS mouse.
        // Negative coordinates keep it outside the framebuffer.
        input.capturePointer = null;
        if (env.get("BT_SHOOT") != null) {
            // BT_ZOOM multiplies the starting meadow fit; BT_CAM centres a tile
            // or follows the staged guest (BT_CAM=guest).
            // These use the normal camera transform and never affect live play.
            if (env.get("BT_ZOOM")) |v| {
                const factor = finiteInRange(std.fmt.parseFloat(f32, v) catch 1, 0.5, 4, 1);
                game.grid.zoom(game.grid.scale * (factor - 1));
            }
            if (env.get("BT_CAM")) |v| {
                var parts = std.mem.splitScalar(u8, v, ',');
                const guest = std.mem.eql(u8, v, "guest");
                const x = if (guest) game.guests.x else finiteInRange(std.fmt.parseFloat(f32, parts.next() orelse "") catch 0, 0, @floatFromInt(game.gridWidth - 1), 0);
                const y = if (guest) game.guests.y else finiteInRange(std.fmt.parseFloat(f32, parts.next() orelse "") catch 0, 0, @floatFromInt(game.gridHeight - 1), 0);
                game.captureCamera = .{ .x = x, .y = y };
                game.captureFollowGuest = guest;
            }
            spawners.syncMeadow(&game.world, &game.grid);
            if (env.get("BT_POINTER")) |v| {
                var parts = std.mem.splitScalar(u8, v, ',');
                const x = std.fmt.parseFloat(f32, parts.next() orelse "") catch -100;
                const y = std.fmt.parseFloat(f32, parts.next() orelse "") catch -100;
                if (std.math.isFinite(x) and std.math.isFinite(y)) input.capturePointer = .{ .x = x, .y = y };
            }
        }
        if (useSavedWindowMode) settings.apply(settings.windowMode);

        // Steam comes up after the save so offline unlocks can be re-asserted.
        if (!build_options.beta) steam.init(env);
        if (!game.hasSavedGame and env.get("BT_LANG") == null) {
            if (steam.gameLanguage()) |lang| if (locale.fromSteam(lang)) |supported| {
                locale.set(supported);
            };
        }
        // Dev: BT_RESET_ACHIEVEMENTS=1 wipes local unlocks + stats (and the
        // Steam ones when connected) so triggers can be re-tested.
        if (env.get("BT_RESET_ACHIEVEMENTS") != null) {
            game.achievementTracker.reset();
            game.stats = .{};
            steam.resetAll();
            std.debug.print("[achievements] local unlocks and stats reset\n", .{});
        }
        game.syncAchievementsToSteam();
        return game;
    }

    pub fn deinit(self: *@This()) void {
        self.saveQueue.finish(self.allocator, self.io) catch |err| std.debug.print("Could not finish autosave: {}\n", .{err});
        soft.deinit();
        guest_art.deinit();
        self.grid.deinit();
        self.textures.deinit();
        self.hud.deinit();
        self.world.deinit();
        self.metrics.deinit();
        self.floatingTexts.deinit();
        self.upgradeTree.deinit();
        self.audio.deinit();
        self.allocator.free(self.savePath);
        text.unload();
        ui.title_screen.deinit();
        ui.prompt_icons.deinit();
        input.deinit();
        steam.deinit();

        rl.closeWindow();
        rl.unloadImage(self.windowIcon);
    }

    pub fn run(self: *@This()) !void {
        defer self.saveProgress() catch |err| std.debug.print("Could not save progress: {}\n", .{err});
        // Dev: BT_SHOOT=N renders N frames, writes a screenshot, then exits.
        const shootAt: ?u32 = blk: {
            const v = self.env.get("BT_SHOOT") orelse break :blk null;
            break :blk std.fmt.parseInt(u32, v, 10) catch null;
        };
        // Dev/trailer: BT_CAPTURE=N renders N frames at 30fps, dumping each to
        // steam/art/frames/cap_XXXXX.png (assembled into a video by ffmpeg).
        const captureN: ?u32 = blk: {
            const v = self.env.get("BT_CAPTURE") orelse break :blk null;
            break :blk std.fmt.parseInt(u32, v, 10) catch null;
        };
        // BT_UNCAPPED=1 lifts the cap so benchmark runs measure real headroom.
        if (shootAt != null and self.env.get("BT_UNCAPPED") == null) rl.setTargetFPS(60);
        if (captureN != null) rl.setTargetFPS(30);
        perf.enabled = self.env.get("BT_PERF") != null;
        defer perf.report();
        var frame: u32 = 0;

        while (!rl.windowShouldClose() and !self.shouldExit) {
            perf.beginFrame();
            // Dev captures choose their own rate.
            if (shootAt == null and captureN == null) settings.pace();
            steam.runCallbacks();
            self.handleCommonInput();
            switch (self.state) {
                .title_screen => try self.drawTitleScreen(),
                .playing => {
                    try self.handlePlayingInput();
                    try self.update();
                    perf.endUpdate();
                    try self.draw();
                },
            }

            frame += 1;
            clock.advance();
            if (captureN) |n| {
                var buf: [96]u8 = undefined;
                const path = std.fmt.bufPrintZ(&buf, "steam/art/frames/cap_{d:0>5}.png", .{frame}) catch unreachable;
                rl.takeScreenshot(path);
                if (frame >= n) self.shouldExit = true;
            }
            if (shootAt) |n| {
                if (frame >= n) {
                    rl.takeScreenshot("bt_shot.png");
                    self.shouldExit = true;
                }
            }
        }
    }

    /// True when a menu/modal owns input: d-pad navigates and the right
    /// stick scrolls instead of driving world shortcuts and the camera.
    fn inMenuContext(self: *const @This()) bool {
        return self.lesson.asking() or self.inspecting or self.paper != null or self.state == .title_screen or self.showOptions or self.showPauseMenu or
            self.showTree or self.showPrestigeDialog or self.showDiscoveries or self.book.open;
    }

    fn canShowToast(self: *const @This()) bool {
        return !self.inMenuContext() and !self.cinematic and !self.dock.shop and !self.plantMenu.brushActive();
    }

    fn footer(self: *const @This()) f32 {
        if (self.plantMenu.brushActive()) return ui.plant_menu.layout(0, self.width, self.height).caption.y;
        return self.height - (if (self.compactHud) compact.dockSpace else 0);
    }

    /// Handle input common to all game states (fullscreen, window resize)
    fn handleCommonInput(self: *@This()) void {
        input.beginFrame(self.inMenuContext() and !self.inspecting and !self.showTree and !self.book.open, self.state == .title_screen or self.showPauseMenu or self.lesson.asking());
        if (self.canShowToast() and self.achievementToasts.clicked(self.width, self.footer())) {
            self.showTree = false;
            self.showPrestigeDialog = false;
            self.showPauseMenu = false;
            self.showOptions = false;
            self.isPaused = false;
            self.plantMenu.dropBrush();
            self.isDragging = false;
            self.showDiscoveries = true;
        }
        // Keep the ambient audio bed looping in every state, and allow muting.
        self.audio.update(clock.frameTime(), .{
            .season = self.calendar.season(),
            .night = self.sky.nightFactor() > 0.5,
            .wet = self.state == .playing and weather.raining(self.sky.timeOfDay()),
            .butterflies = self.calendar.migration(),
        });
        if (rl.isKeyPressed(rl.KeyboardKey.n)) self.audio.toggleMute();

        // Alt+Enter toggles between windowed and the chosen fullscreen mode.
        if (rl.isKeyPressed(rl.KeyboardKey.enter) and rl.isKeyDown(rl.KeyboardKey.left_alt)) {
            settings.toggleQuick();
        }

        // Cmd/Ctrl +/- adjusts the UI scale; Cmd/Ctrl 0 resets it.
        const mod = rl.isKeyDown(rl.KeyboardKey.left_super) or rl.isKeyDown(rl.KeyboardKey.right_super) or
            rl.isKeyDown(rl.KeyboardKey.left_control) or rl.isKeyDown(rl.KeyboardKey.right_control);
        if (mod) {
            if (rl.isKeyPressed(rl.KeyboardKey.equal) or rl.isKeyPressed(rl.KeyboardKey.kp_add)) ui_scale.adjustUser(0.1);
            if (rl.isKeyPressed(rl.KeyboardKey.minus) or rl.isKeyPressed(rl.KeyboardKey.kp_subtract)) ui_scale.adjustUser(-0.1);
            if (rl.isKeyPressed(rl.KeyboardKey.zero) or rl.isKeyPressed(rl.KeyboardKey.kp_0)) ui_scale.resetUser();
        }
        ui_scale.refresh();

        // React to logical-size changes (window resize or UI-scale change):
        // re-center the grid viewport and carry the bees along with it.
        const currentWidth = ui_scale.width();
        const currentHeight = ui_scale.height();
        if (currentWidth != self.width or currentHeight != self.height) {
            const oldOffset = self.grid.offset;
            self.grid.updateViewport(currentWidth, currentHeight);
            self.translateBees(.{
                .x = self.grid.offset.x - oldOffset.x,
                .y = self.grid.offset.y - oldOffset.y,
            });
            self.width = currentWidth;
            self.height = currentHeight;
        }
        // Apply capture framing after the first-frame window resize as well.
        if (self.captureCamera) |fixed| {
            const tile = if (self.captureFollowGuest and self.guests.active != null)
                rl.Vector2.init(self.guests.x, self.guests.y)
            else
                fixed;
            const pos = utils.isoToXY(tile.x + 0.5, tile.y + 0.5, 32, 32, self.grid.offset.x, self.grid.offset.y, self.grid.scale);
            const delta = rl.Vector2.init(self.width / 2 - pos.x - 16 * self.grid.scale, self.height / 2 - pos.y);
            self.cameraOffset.x += delta.x;
            self.cameraOffset.y += delta.y;
            self.grid.offset.x += delta.x;
            self.grid.offset.y += delta.y;
            spawners.syncMeadow(&self.world, &self.grid);
        }
    }

    fn drawTitleScreen(self: *@This()) !void {
        rl.beginDrawing();
        defer rl.endDrawing();
        ui_scale.begin();
        defer ui_scale.end();
        defer if (!self.cinematic) input.drawCursor();

        rl.clearBackground(theme.CatppuccinMocha.Color.base);

        // Cozy animated sky behind the title, with a subtle darkening wash so
        // the menu text stays readable.
        self.sky.drawBackground(self.width, self.height);
        self.sky.drawCelestial(self.width, self.height);
        seasonal.draw(&self.calendar, self.width, self.height, settings.effectDivisor());
        rl.drawRectangle(0, 0, @intFromFloat(self.width), @intFromFloat(self.height), rl.Color.init(20, 20, 40, 90));

        if (self.showOptions) {
            if (rl.isKeyPressed(rl.KeyboardKey.escape) or input.cancelPressed()) self.showOptions = false;
            self.drawAndHandleOptions();
            return;
        }
        const action = ui.title_screen.draw(self.width, self.height, self.hasSavedGame);
        switch (action) {
            .play => {
                self.state = .playing;
                if (!self.hasSavedGame) self.offerTour();
                if (self.calendar.away >= 60) {
                    self.paper = .today;
                    self.focusPaper = true;
                }
            },
            .new_game => {
                try self.startNewGame();
                self.state = .playing;
            },
            .quit => self.shouldExit = true,
            .options => self.openOptions(),
            .none => {},
        }
    }

    /// Options overlay (title screen and pause menu). Applies changes live;
    /// they persist through the normal save.
    fn drawAndHandleOptions(self: *@This()) void {
        const action = ui.options.draw(.{
            .screenWidth = self.width,
            .screenHeight = self.height,
            .windowMode = settings.windowMode,
            .language = locale.current(),
            .musicVolume = self.audio.musicVolume,
            .fxVolume = self.audio.fxVolume,
            .muted = self.audio.muted,
            .compactHud = self.compactHud,
            .uiScale = ui_scale.user(),
            .uiScaleMax = ui_scale.maxUser(),
            .cursorSnap = settings.cursorSnap,
            .flowerCards = settings.flowerCards,
            .style = theme.style,
            .frameRate = settings.frameRate,
            .lightEffects = settings.lightEffects,
            .offerTour = settings.offerTour,
            .canTour = self.state == .playing,
        });
        switch (action) {
            .none => {},
            .back => self.showOptions = false,
            .window_mode => |m| settings.apply(m),
            .language => |l| locale.set(l),
            .music_volume => |v| self.audio.setMusicVolume(v),
            .fx_volume => |change| {
                self.audio.setFxVolume(change.value);
                // One sample per change, not one per frame of a drag.
                if (change.done) self.audio.playCollect();
            },
            .muted => |v| if (v != self.audio.muted) self.audio.toggleMute(),
            .compact_hud => |v| if (v != self.compactHud) self.toggleHud(),
            .ui_scale => |s| ui_scale.setUser(s),
            .cursor_snap => |v| settings.cursorSnap = v,
            .flower_cards => |v| settings.flowerCards = v,
            .style => |v| theme.setStyle(v),
            .frame_rate => |v| settings.frameRate = v,
            .light_effects => |v| settings.lightEffects = v,
            .offer_tour => |v| settings.offerTour = v,
            .start_tour => {
                self.unpause();
                self.startTour();
            },
        }
    }

    fn pause(self: *@This()) void {
        self.isDragging = false;
        self.showPauseMenu = true;
        self.isPaused = true;
        ui.pause_menu.open();
        self.saveProgress() catch |err| std.debug.print("Could not save progress: {}\n", .{err});
    }

    fn unpause(self: *@This()) void {
        self.showOptions = false;
        self.showPauseMenu = false;
        self.isPaused = false;
        self.waitForWorldRelease = input.confirmDown();
    }

    /// A new game opens with Bea's question, unless the player turned it off.
    fn offerTour(self: *@This()) void {
        self.lesson = .{};
        if (!settings.offerTour) return;
        self.lesson.go(.ask);
        ui.lesson_view.openQuestion();
    }

    fn startTour(self: *@This()) void {
        self.introLeft = 0;
        self.dock.dismiss();
        self.plantMenu.dropBrush();
        self.lesson.go(.welcome);
        self.waitForWorldRelease = true;
    }

    pub fn lessonInPaper(self: *const @This()) bool {
        return self.paper != null and (self.lesson.step == .market or self.lesson.step == .trade);
    }

    fn lessonAction(self: *@This(), action: ui.lesson_view.Action) void {
        switch (action) {
            .none => return,
            .next => self.lesson.next(),
            .end => self.lesson.go(.off),
        }
        self.isDragging = false;
        self.waitForWorldRelease = true;
    }

    /// Bea on the meadow, with a ring around what she is talking about.
    fn drawLesson(self: *@This()) void {
        if (!self.lesson.active() or self.inMenuContext()) return;
        const live = golden.active or self.broadcast.challenge.left > 0 or self.broadcast.mode != .regular;
        // Under the honey bar and any live event. On a short window the
        // expanded bee shop reaches up there, so the card sits beside it.
        const at = if (!self.compactHud and self.height < 740) rl.Vector2.init(252, 134) else rl.Vector2.init(12, if (live) 118 else 68);
        self.lessonAction(ui.lesson_view.card(&self.lesson, self.width, at));
        const tab: usize = switch (self.lesson.step) {
            .welcome => return ui.lesson_view.point(rl.Rectangle.init(12, 12, if (self.compactHud) compact.honeyWidth(self.width) else @min(440, @max(260, self.width * 0.48 - 20)), 48)),
            .pick => 1,
            .hire => if (self.dock.shop) return else 0,
            .research => 2,
            .patterns => 3,
            .withered => {
                const tile = self.lessonFlower orelse return;
                const spot = self.tileCenter(tile.x, tile.y);
                const s = self.grid.scale;
                return ui.lesson_view.point(rl.Rectangle.init(spot.x - 15 * s, spot.y - 26 * s, 30 * s, 34 * s));
            },
            else => return,
        };
        if (self.compactHud) {
            if (!self.plantMenu.brushActive()) ui.lesson_view.point(compact.tabBox(self.width, self.height, tab));
        } else if (tab == 1) ui.lesson_view.point(ui.action_hud.gardenBox(self.height)) else if (tab == 2) ui.lesson_view.point(ui.action_hud.treeBox(self.height));
    }

    /// Whether the player can see and click this spot past Bea's card and the
    /// toolbars.
    fn inOpenMeadow(self: *const @This(), p: rl.Vector2) bool {
        const left: f32 = if (self.compactHud) 30 else 270;
        if (p.x < left or p.x > self.width - 30 or p.y < 100 or p.y > self.height - 100) return false;
        return p.y > 330 or p.x > (if (self.compactHud) @as(f32, 480) else 710);
    }

    /// Bea needs a withered flower to talk about, and a new meadow rarely has
    /// one. Use the closest in view, or let an open flower wither. It leaves
    /// what the player planted alone when it can.
    fn stageWithered(self: *@This()) !void {
        if (self.lesson.step != .withered) {
            self.lessonFlower = null;
            return;
        }
        if (self.lessonFlower) |tile| if (self.witheredAt(tile.x, tile.y)) return;
        self.lessonFlower = null;
        const middle = rl.Vector2.init(self.width / 2, self.height / 2);
        var best: ?u32 = null;
        var bestScore = std.math.inf(f32);
        var flowers = self.world.iterateFlowers();
        while (flowers.next()) |entity| {
            const growth = self.world.getFlowerGrowth(entity) orelse continue;
            const pos = self.world.getGridPosition(entity) orelse continue;
            if (growth.isSuper) continue;
            const x: i32 = @intFromFloat(@floor(pos.x));
            const y: i32 = @intFromFloat(@floor(pos.y));
            const spot = self.tileCenter(x, y);
            var score = std.math.hypot(spot.x - middle.x, spot.y - middle.y);
            if (!self.inOpenMeadow(spot)) score += 1e6;
            // Clear of the hive, so the ring points at one thing.
            if (@max(@abs(x - self.hiveTile().x), @abs(y - self.hiveTile().y)) < 3) score += 5e3;
            if (!growth.isRotten) {
                score += 1e4;
                if (meadow_plan.get(x, y) != null) score += 1e5;
                if (growth.state < 4) score += 2e4;
            }
            if (score >= bestScore) continue;
            bestScore = score;
            best = entity;
            self.lessonFlower = .{ .x = x, .y = y };
        }
        if (best == null) {
            // Not a single flower: put one next to the hive.
            const hive = self.hiveTile();
            const spot: grid_mod.Tile = .{ .x = hive.x + 2, .y = hive.y + 1 };
            if (self.world.hasFlowerAtGrid(spot.x, spot.y)) return;
            best = try spawners.spawnFlower(&self.world, &self.textures, .rose, spot.x, spot.y);
            self.cachedFlowerCount = self.world.entityToFlowerGrowth.count();
            self.lessonFlower = spot;
        }
        const growth = self.world.getFlowerGrowth(best.?) orelse return;
        const life = self.world.getLifespan(best.?) orelse return;
        if (growth.isRotten) return;
        growth.state = 4;
        lifespan_system.rotFlower(&self.world, best.?, growth, life);
    }

    /// Enter, or A on the open meadow, moves on from something Bea says.
    fn lessonConfirmed(self: *@This()) bool {
        if (!self.lesson.step.talk() or self.plantMenu.brushActive()) return false;
        if (rl.isKeyPressed(.enter) and !rl.isKeyDown(.left_alt)) return true;
        return input.gamepadActive() and input.confirmPressed() and !input.pointerInUi() and !self.waitForWorldRelease;
    }

    /// A visitor's offer is on the market page. Everything else starts on Today.
    fn openPaper(self: *@This()) void {
        self.paper = if (newspaper.offer(&self.calendar) != null) .market else .today;
        self.focusPaper = true;
        self.isDragging = false;
    }

    fn openOptions(self: *@This()) void {
        self.showOptions = true;
        ui.options.open();
    }

    fn openBook(self: *@This(), page: handbook.Page) void {
        self.isDragging = false;
        self.book.fromPause = self.showPauseMenu;
        self.showPauseMenu = false;
        self.book.open = true;
        self.book.focusNext = true;
        self.book.read(page);
        input.setStepMode(false);
        input.consumeConfirm();
    }

    fn closeBook(self: *@This()) void {
        self.book.open = false;
        self.showPauseMenu = self.book.fromPause;
        self.book.fromPause = false;
        self.waitForWorldRelease = input.confirmDown();
    }

    fn closeDiscoveries(self: *@This()) void {
        self.showDiscoveries = false;
        self.book.open = self.book.inDiscoveries;
        self.book.focusNext = self.book.open;
        self.book.inDiscoveries = false;
        self.waitForWorldRelease = input.confirmDown();
    }

    fn toggleHud(self: *@This()) void {
        self.dock.dismiss();
        self.compactHud = !self.compactHud;
        self.waitForWorldRelease = input.confirmDown();
        self.isDragging = false;
    }

    /// Handle input specific to playing state
    fn handlePlayingInput(self: *@This()) !void {
        if (self.lesson.asking()) return;
        if (self.book.open) {
            if (input.cancelPressed() or rl.isKeyPressed(.escape) or rl.isKeyPressed(.f1) or input.startPressed()) self.closeBook();
            return;
        }
        if (self.cinematic) {
            if (input.cinematicPressed() or rl.isKeyPressed(.escape) or input.cancelPressed() or input.confirmPressed()) {
                self.cinematic = false;
                self.tour = .{};
                if (input.confirmPressed()) {
                    input.consumeConfirm();
                    self.waitForWorldRelease = true;
                }
            } else if (input.holdShotPressed()) self.tour.paused = !self.tour.paused;
            return;
        }
        if (self.paper) |*page| {
            if (input.newspaperPressed() or rl.isKeyPressed(.escape) or input.cancelPressed()) {
                self.paper = null;
                self.calendar.away = 0;
                self.waitForWorldRelease = input.confirmDown();
            } else {
                const cycle = input.shoulderCycle();
                if (cycle != 0) {
                    page.* = newspaper.cyclePage(page.*, cycle);
                    self.focusPaper = true;
                }
            }
            return;
        }
        if (self.inspecting) {
            if (input.inspectPressed() or input.cancelPressed() or rl.isKeyPressed(.escape) or input.startPressed()) {
                self.inspecting = false;
                self.waitForWorldRelease = input.confirmDown();
            } else if (input.cinematicPressed()) {
                self.inspecting = false;
                self.cinematic = true;
            }
            return;
        }
        const pausedMenu = self.showPauseMenu and !self.showOptions;
        if (pausedMenu or !self.inMenuContext()) {
            if (rl.isKeyPressed(.f1) or (pausedMenu and input.pauseBookPressed())) {
                self.openBook(self.book.hint orelse self.book.page);
                return;
            }
            if (rl.isKeyPressed(.u) or (pausedMenu and input.plantPressed())) {
                self.toggleHud();
                return;
            }
        }
        if ((pausedMenu or !self.inMenuContext()) and input.newspaperPressed()) {
            if (pausedMenu) self.unpause();
            self.openPaper();
            input.consumeConfirm();
            return;
        }
        if (!self.inMenuContext()) {
            if (self.compactHud and rl.isKeyPressed(.q)) {
                self.plantMenu.dropBrush();
                self.dock.toggleShop();
                self.isDragging = false;
                return;
            }
            if (input.inspectPressed()) {
                self.inspecting = true;
                self.isDragging = false;
                input.setStepMode(false);
                return;
            }
            if (input.cinematicPressed()) {
                self.inspecting = false;
                self.cinematic = true;
                self.isDragging = false;
                return;
            }
        }
        // Handle Escape key (or gamepad B) - close popups first, then
        // show/hide pause menu
        if (rl.isKeyPressed(rl.KeyboardKey.escape) or input.cancelPressed()) {
            if (self.showOptions) {
                self.showOptions = false;
                return;
            } else if (self.showDiscoveries) {
                self.closeDiscoveries();
                return;
            } else if (self.showPrestigeDialog) {
                if (!ui.prestige_view.cancelConfirmation()) self.closePrestige();
                return;
            } else if (self.showTree) {
                if (!ui.tree_view.back()) self.showTree = false;
                return;
            } else if (self.dock.shop) {
                self.dock.dismiss();
                return;
            } else if (self.showPauseMenu) {
                self.unpause();
                return;
            } else if (self.plantMenu.brushActive()) {
                self.plantMenu.dropBrush();
                return;
            } else {
                self.pause();
                return;
            }
        }

        // Gamepad Start: pause toggle (only over the plain world, so it never
        // silently closes another menu).
        if (input.startPressed()) {
            // From Options too: Start always goes straight back to the meadow.
            if (self.showPauseMenu) {
                self.unpause();
                return;
            } else if (!self.inMenuContext()) {
                self.pause();
                return;
            }
        }

        // Gamepad Y: upgrade tree toggle.
        if (input.treePressed()) {
            if (self.showTree) {
                self.showTree = false;
                return;
            } else if (!self.inMenuContext()) {
                self.showTree = true;
                ui.tree_view.open();
                return;
            }
        }

        if (rl.isKeyPressed(.b) and !self.inMenuContext()) {
            self.showDiscoveries = true;
            return;
        }
        // Block input when popup, pause menu, tree, or prestige dialog is open
        if (self.showPauseMenu or self.showTree or self.showPrestigeDialog or self.showDiscoveries) {
            self.plantMenu.lift();
            self.plantMenu.waitForRelease = true;
            return;
        }
        if (rl.isKeyPressed(.g) or rl.isKeyPressed(.p) or input.plantPressed()) {
            if (self.plantMenu.brushActive()) self.plantMenu.dropBrush() else self.takeBrush();
            return;
        }
        const mousePos = input.pointerPos();
        const mouseInPanel = input.pointerInUi();
        if (self.lessonConfirmed()) {
            input.consumeConfirm();
            self.lessonAction(.next);
            return;
        }
        if (self.dock.shop and !mouseInPanel and input.confirmPressed()) {
            self.dock.dismiss();
            self.waitForWorldRelease = true;
            input.consumeConfirm();
            return;
        }
        if (self.waitForWorldRelease) {
            self.waitForWorldRelease = input.confirmDown();
            return;
        }
        if (rl.isKeyPressed(.h) or rl.isKeyPressed(.home)) {
            self.recenterHive();
            return;
        }
        if (golden.active and !mouseInPanel and input.confirmPressed()) {
            var center = self.tileCenter(golden.x, golden.y);
            center.y -= 8 * self.grid.scale;
            if (rl.checkCollisionPointCircle(mousePos, center, @max(15, 17 * self.grid.scale)) or (self.collectBox != null and rl.checkCollisionPointRec(mousePos, self.collectBox.?))) {
                self.waitForWorldRelease = true;
                self.isDragging = false;
                input.consumeConfirm();
                if (!self.resources.isAtCapacity()) {
                    if (golden.tryClaim(golden.x, golden.y, self.resources.honeyPerSec)) |reward| {
                        const stored = self.resources.addBonus(reward);
                        self.prestige.trackHoney(stored);
                        self.stats.lifetimeHoney += stored;
                        self.floatingTexts.spawn(@floatFromInt(golden.x), @floatFromInt(golden.y), stored) catch {};
                        self.audio.playCollect();
                    }
                }
                return;
            }
        }

        if (self.guestNoticed and !mouseInPanel and !self.plantMenu.brushActive() and input.confirmPressed()) {
            if (self.guests.greet()) |_| {
                self.waitForWorldRelease = true;
                self.isDragging = false;
                input.consumeConfirm();
                const stored = self.resources.addBonus(guests.gift(self.resources.honeyPerSec));
                self.guests.gave = stored;
                self.prestige.trackHoney(stored);
                self.stats.lifetimeHoney += stored;
                if (stored > 0) self.floatingTexts.spawn(self.guests.x, self.guests.y, stored) catch {};
                self.audio.playShopBuy();
                return;
            }
        }

        const wheelMove = rl.getMouseWheelMove();
        if (wheelMove != 0.0) self.grid.zoom(wheelMove * 0.3);

        if (!self.plantMenu.brushActive() and rl.isKeyPressed(.e)) {
            self.takeBrush();
            self.plantMenu.pick(.eraser);
            return;
        }

        if (self.plantMenu.brushActive()) {
            self.isDragging = false;
            if (rl.isMouseButtonPressed(.right)) {
                self.plantMenu.dropBrush();
                return;
            }
            ui.plant_menu.handleKeys(&self.plantMenu, self.eraserLevel());
            if (self.plantMenu.waitForRelease) {
                if (!input.confirmDown()) self.plantMenu.waitForRelease = false;
                return;
            }
            const target = if (mouseInPanel) null else self.gardenTarget();
            const drawing = self.plantMenu.lastPaintX >= 0;
            // Removing a sprite can expose another flower under a pointer that
            // never moved. Wait for a real move before taking the next one.
            const moved = !drawing or !(self.plantMenu.erasing() or self.plantMenu.snapped) or
                @abs(mousePos.x - self.lastMousePos.x) + @abs(mousePos.y - self.lastMousePos.y) >= 4;
            const released = input.confirmReleased();
            if (moved and (input.confirmDown() or (released and drawing))) {
                if (target) |tile| {
                    if (tile.x != self.plantMenu.lastPaintX or tile.y != self.plantMenu.lastPaintY) {
                        self.lastMousePos = mousePos;
                        self.plantMenu.snapped = !std.meta.eql(tile, self.grid.getHoveredTile() orelse tile);
                        try self.paintGardenStroke(tile.x, tile.y);
                    }
                }
            }
            if (released or target == null) self.plantMenu.lift();
            try self.handleWorldShortcuts();
            return;
        }

        // Withered flowers go on the press, so clearing a patch is as fast
        // as the player can click.
        if (input.confirmPressed() and !mouseInPanel) {
            if (self.gardenTarget()) |tile| {
                if (self.clearWithered(tile.x, tile.y)) {
                    self.isDragging = false;
                    return;
                }
            }
        }

        if (input.confirmPressed() and !mouseInPanel) {
            self.isDragging = true;
            self.lastMousePos = mousePos;
            self.clickStartPos = mousePos;
        }

        if (input.confirmReleased()) {
            if (self.isDragging and !mouseInPanel) {
                self.handleMouseClick(mousePos);
            }
            self.isDragging = false;
        }

        if (self.isDragging) {
            const mouseDelta = rl.Vector2.init(mousePos.x - self.lastMousePos.x, mousePos.y - self.lastMousePos.y);
            self.cameraOffset.x += mouseDelta.x;
            self.cameraOffset.y += mouseDelta.y;
            self.grid.offset.x += mouseDelta.x;
            self.grid.offset.y += mouseDelta.y;
            // Panning must stay visual-only: bee targets are recomputed from
            // the new offset every frame, so bees left at their old screen
            // positions would chase moving targets and stall production.
            self.translateBees(mouseDelta);
            self.lastMousePos = mousePos;
        }

        try self.handleWorldShortcuts();
    }

    /// World-mode shortcuts, gamepad and keyboard: camera pan (right stick /
    /// WASD/arrows), zoom (triggers / +-), X plants on the hovered tile,
    /// LB/RB cycle the buy quantity, and d-pad / 1-4 quick-buy one bee.
    fn handleWorldShortcuts(self: *@This()) !void {
        // Panning moves the camera, so the world shifts the other way (same
        // bookkeeping as a mouse drag).
        const pan = input.cameraPan();
        if (pan.x != 0 or pan.y != 0) {
            const delta = rl.Vector2.init(-pan.x, -pan.y);
            self.cameraOffset.x += delta.x;
            self.cameraOffset.y += delta.y;
            self.grid.offset.x += delta.x;
            self.grid.offset.y += delta.y;
            self.translateBees(delta);
        }

        const zoom = input.zoomAxis();
        if (zoom != 0) {
            self.grid.zoom(zoom * 2.0 * rl.getFrameTime());
        }

        // While a brush is out these buttons belong to the tray.
        if (!self.plantMenu.brushActive()) {
            const cycle = input.shoulderCycle();
            if (cycle != 0) ui.action_hud.cycleBuyQty(cycle);

            // Quick buys: one bee per press, mapped by direction/number.
            if (input.quickBuyPressed(.up)) try self.quickBuyBee(.buy_worker_bee);
            if (input.quickBuyPressed(.left)) try self.quickBuyBee(.buy_swift_bee);
            if (input.quickBuyPressed(.right)) try self.quickBuyBee(.buy_efficient_bee);
            if (input.quickBuyPressed(.down)) try self.quickBuyBee(.buy_gardener_bee);
        }

        // Tile snap: over the grid, gentle stick flicks step tile-by-tile
        // (input.zig's step zone), a released stick settles on the tile
        // center, and a hard push flies the cursor freely.
        const hovered = self.grid.getHoveredTile();
        const snapActive = settings.cursorSnap and input.gamepadActive() and !input.pointerInUi() and hovered != null;
        input.setStepMode(snapActive);
        if (snapActive) {
            const tile = hovered.?;
            input.magnetPull(self.tileCenter(tile.x, tile.y));
            if (input.takeStep()) |dir| {
                if (self.stepTarget(tile.x, tile.y, dir)) |center| {
                    input.warpCursor(center);
                }
            }
        }
    }

    fn recenterHive(self: *@This()) void {
        const before = self.grid.offset;
        self.grid.updateOffset();
        self.translateBees(.{ .x = self.grid.offset.x - before.x, .y = self.grid.offset.y - before.y });
        self.cameraOffset = .{ .x = 0, .y = 0 };
        self.isDragging = false;
        self.waitForWorldRelease = true;
        input.setStepMode(false);
    }

    fn focusFlower(self: *@This()) void {
        if (!golden.active) return;
        const center = self.tileCenter(golden.x, golden.y);
        const delta = rl.Vector2.init(self.width / 2 - center.x, self.height / 2 - center.y);
        self.cameraOffset.x += delta.x;
        self.cameraOffset.y += delta.y;
        self.grid.offset.x += delta.x;
        self.grid.offset.y += delta.y;
        self.translateBees(delta);
        // The button press and its release must never paint or collect.
        self.isDragging = false;
        self.waitForWorldRelease = true;
        input.setStepMode(false);
        input.warpCursor(.{ .x = self.width / 2, .y = self.height / 2 });
    }

    /// Screen-space center of a tile's diamond top face.
    fn tileCenter(self: *const @This(), x: i32, y: i32) rl.Vector2 {
        const pos = utils.isoToXY(@floatFromInt(x), @floatFromInt(y), self.grid.tileWidth, self.grid.tileHeight, self.grid.offset.x, self.grid.offset.y, self.grid.scale);
        return rl.Vector2.init(pos.x + 16 * self.grid.scale, pos.y + 8 * self.grid.scale);
    }

    /// Neighbor to step to for a stick push, by explicit intent sectors:
    /// pushes within ~20° of screen-horizontal or -vertical mean the screen
    /// cross (the grid diagonals), and any clearly mixed push means that
    /// quadrant's shallow neighbor (the grid cardinals, which sit only ~27°
    /// off horizontal on screen and are nearly impossible to aim at with a
    /// nearest-angle rule). Out-of-bounds targets fall back to the best
    /// aligned in-bounds neighbor so borders stay forgiving.
    fn stepTarget(self: *const @This(), tx: i32, ty: i32, dir: rl.Vector2) ?rl.Vector2 {
        const deg = std.math.atan2(dir.y, dir.x) * 180.0 / std.math.pi;
        const a = @abs(deg);
        var dx: i32 = 0;
        var dy: i32 = 0;
        if (a <= 20) {
            dx = 1;
            dy = -1; // screen right
        } else if (a >= 160) {
            dx = -1;
            dy = 1; // screen left
        } else if (deg > 0) { // lower half (screen y grows downward)
            if (deg < 70) {
                dx = 1; // down-right shallow
            } else if (deg <= 110) {
                dx = 1;
                dy = 1; // screen down
            } else {
                dy = 1; // down-left shallow
            }
        } else { // upper half
            if (deg > -70) {
                dy = -1; // up-right shallow
            } else if (deg >= -110) {
                dx = -1;
                dy = -1; // screen up
            } else {
                dx = -1; // up-left shallow
            }
        }
        const nx = tx + dx;
        const ny = ty + dy;
        if (nx >= 0 and ny >= 0 and nx < @as(i32, @intCast(self.gridWidth)) and ny < @as(i32, @intCast(self.gridHeight))) {
            return self.tileCenter(nx, ny);
        }
        return self.bestAlignedNeighbor(tx, ty, dir);
    }

    /// The in-bounds neighbor of (tx, ty) whose on-screen direction best
    /// matches `dir` (a normalized stick vector) — comparing in screen space
    /// so the isometric projection is handled for free. Null when nothing
    /// aligns even loosely.
    fn bestAlignedNeighbor(self: *const @This(), tx: i32, ty: i32, dir: rl.Vector2) ?rl.Vector2 {
        const cur = self.tileCenter(tx, ty);
        var best: ?rl.Vector2 = null;
        var bestDot: f32 = 0.35;
        var dy: i32 = -1;
        while (dy <= 1) : (dy += 1) {
            var dx: i32 = -1;
            while (dx <= 1) : (dx += 1) {
                if (dx == 0 and dy == 0) continue;
                const nx = tx + dx;
                const ny = ty + dy;
                if (nx < 0 or ny < 0 or nx >= @as(i32, @intCast(self.gridWidth)) or ny >= @as(i32, @intCast(self.gridHeight))) continue;
                const c = self.tileCenter(nx, ny);
                const vx = c.x - cur.x;
                const vy = c.y - cur.y;
                const len = @sqrt(vx * vx + vy * vy);
                if (len == 0) continue;
                const dot = (vx * dir.x + vy * dir.y) / len;
                if (dot > bestDot) {
                    bestDot = dot;
                    best = c;
                }
            }
        }
        return best;
    }

    /// Buy bees without opening any UI (d-pad / number-key shortcut), honoring
    /// the selected purchase quantity. Locked types no-op so the mapping stays
    /// stable; the "-cost" popup at the cursor is the success feedback (same
    /// as shop purchases).
    fn quickBuyBee(self: *@This(), buyAction: actions.BuyAction) !void {
        const unlocked = switch (buyAction) {
            .buy_worker_bee => true,
            .buy_swift_bee => self.upgradeTree.hasEffect(.bee_unlock_swift),
            .buy_efficient_bee => self.upgradeTree.hasEffect(.bee_unlock_efficient),
            .buy_gardener_bee => self.upgradeTree.hasEffect(.bee_unlock_gardener),
        };
        if (!unlocked) return;

        var handler = self.createActionHandler();
        const honeyBefore = self.resources.honey;
        const milestoneBefore = self.milestoneMulFor(buyAction);
        var delta: i32 = 0;
        // Bulk buy: repeat until the quantity is met or honey runs out.
        var n: u32 = 0;
        while (n < ui.action_hud.effectiveBuyQty()) : (n += 1) {
            const result = try handler.handleBuy(buyAction);
            if (result.beeCountDelta == 0) break;
            delta += result.beeCountDelta;
        }
        if (delta > 0) {
            self.lesson.hired();
            self.cachedBeeCount += @intCast(delta);
            self.largestPurchase = @max(self.largestPurchase, @as(u32, @intCast(delta)));
            self.celebrateMilestone(buyAction, milestoneBefore);
            try self.spawnSpendFeedback(honeyBefore);
            ui.action_hud.flashSlot(switch (buyAction) {
                .buy_worker_bee => 0,
                .buy_swift_bee => 1,
                .buy_efficient_bee => 2,
                .buy_gardener_bee => 3,
            });
        }
    }

    fn handleMouseClick(self: *@This(), mousePos: rl.Vector2) void {
        const dragDistance = @sqrt((mousePos.x - self.clickStartPos.x) * (mousePos.x - self.clickStartPos.x) +
            (mousePos.y - self.clickStartPos.y) * (mousePos.y - self.clickStartPos.y));

        // Generous threshold so a small hand-wobble during a click still counts
        // as a click, not a camera drag.
        if (dragDistance >= 12.0) return;

        const target = self.gardenTarget();
        if (target != null and std.meta.eql(target.?, self.hiveTile())) {
            self.hiveClickStreak +|= 1;
            self.hiveBuzzUntil = clock.time() + 0.85;
            // A click elsewhere can reset the streak before the next half-second poll.
            if (self.hiveClickStreak == achievements.HIVE_CLICKS_DONT_POKE and !self.achievementTracker.isUnlocked(.dont_poke_the_hive)) {
                self.evaluateAchievements();
            }
            return;
        }
        // Tiles do nothing on their own. Brushes come from Garden, G or X.
        self.hiveClickStreak = 0;
    }

    fn inMeadow(self: *const @This(), tile: grid_mod.Tile) bool {
        return tile.x >= 0 and tile.y >= 0 and tile.x < @as(i32, @intCast(self.gridWidth)) and tile.y < @as(i32, @intCast(self.gridHeight)) and
            !std.meta.eql(tile, self.hiveTile());
    }

    fn takeBrush(self: *@This()) void {
        self.dock.dismiss();
        self.isDragging = false;
        self.plantMenu.open();
    }

    fn eraserLevel(self: *const @This()) u16 {
        return self.upgradeTree.level(upgrade_tree.ERASER_ID);
    }

    fn witheredAt(self: *@This(), x: i32, y: i32) bool {
        const entity = self.world.getFlowerAtGrid(x, y) orelse return false;
        const growth = self.world.getFlowerGrowth(entity) orelse return false;
        return growth.isRotten;
    }

    /// Clear a withered flower by hand. Its next flower stays planned.
    fn clearWithered(self: *@This(), x: i32, y: i32) bool {
        const erased = garden_tools.eraseAt(&self.world, self.gridWidth, self.gridHeight, x, y, .withered) catch return false;
        if (erased != .withered) return false;
        self.payForClearing(erased.withered);
        self.lesson.cleared();
        return true;
    }

    /// A little honey for the chore (#72), once per SUPER block. Gardener
    /// sweeps get nothing: auto-clearing must never become income.
    fn payForClearing(self: *@This(), spot: garden_tools.Withered) void {
        self.cachedFlowerCount = self.world.entityToFlowerGrowth.count();
        const reward = rotClearReward(self.resources.honeyPerSec);
        const before = self.resources.honey;
        self.resources.addHoney(reward);
        self.prestige.trackHoney(reward);
        self.stats.lifetimeHoney += reward;
        self.floatingTexts.clearFlower(spot.x, spot.y, self.resources.honey - before) catch {};
        self.audio.playCollect();
    }

    fn drawTray(self: *@This()) void {
        switch (ui.plant_menu.draw(&self.plantMenu, .{
            .left = if (self.compactHud) 14 else 256,
            .width = self.width,
            .height = self.height,
            .honey = self.resources.honey,
            .textures = &self.textures,
            .eraserLevel = self.eraserLevel(),
        })) {
            .none, .picked => {},
            .close => {
                self.plantMenu.dropBrush();
                self.waitForWorldRelease = true;
            },
            .recipe => |flower| {
                self.plantMenu.dropBrush();
                self.openBook(handbook.recipePage(flower));
            },
        }
    }

    /// Fill the cells between pointer samples, including fast drags.
    fn paintGardenStroke(self: *@This(), x: i32, y: i32) !void {
        var stroke = meadow_plan.Stroke.init(self.plantMenu.lastPaintX, self.plantMenu.lastPaintY, x, y);
        while (stroke.next()) |cell| try self.paintGardenCell(cell[0], cell[1]);
    }

    // Planning is free; only planting on an empty tile costs honey.
    fn paintGardenCell(self: *@This(), x: i32, y: i32) !void {
        if (x < 0 or y < 0 or x >= self.gridWidth or y >= self.gridHeight) return;
        if (x == (self.gridWidth - 1) / 2 and y == (self.gridHeight - 1) / 2) return;
        self.plantMenu.lastPaintX = x;
        self.plantMenu.lastPaintY = y;
        const flower = self.plantMenu.flower() orelse {
            const power = self.plantMenu.power(self.eraserLevel());
            // Anyone can clear a withered flower. Research adds the rest.
            if (power == .plans and self.clearWithered(x, y)) return;
            switch (try garden_tools.eraseAt(&self.world, self.gridWidth, self.gridHeight, x, y, power)) {
                .nothing => {},
                .withered => |spot| self.payForClearing(spot),
                .living => {
                    self.cachedFlowerCount = self.world.entityToFlowerGrowth.count();
                    self.audio.playShopBuy();
                },
            }
            return;
        };
        if (!std.meta.eql(meadow_plan.get(x, y), @as(?components.FlowerType, flower))) self.lesson.paintedOne();
        self.book.offer(.planting);
        if (patterns.known.count() == patterns.starters.count() and meadow_plan.count() >= 4) self.book.offer(.hybrids);
        // One stroke clears a withered flower and plants the next.
        _ = self.clearWithered(x, y);
        meadow_plan.set(x, y, flower);
        const before = self.resources.honey;
        const cost = flower.stats().plantCost;
        if (meadow_plan.timing(self.world.hasFlowerAtGrid(x, y), before, cost) == .now and self.resources.spendHoney(cost)) {
            _ = try spawners.spawnFlower(&self.world, &self.textures, flower, x, y);
            _ = try spawners.tryMergeSuperFlower(&self.world, x, y);
            self.cachedFlowerCount = self.world.entityToFlowerGrowth.count();
            try self.spawnSpendFeedback(before);
        }
    }

    /// A species nobody had seen came up. Show it off and offer the brush.
    fn drawNewFlower(self: *@This()) void {
        const new = self.newFlower orelse return;
        self.newFlowerAge += clock.frameTime();
        if (meadow_overlay.drawDiscovery(&self.textures, new.flower, self.tileCenter(new.x, new.y), self.grid.scale, self.newFlowerAge, self.width)) {
            self.takeBrush();
            self.plantMenu.pick(.{ .flower = new.flower });
            self.newFlower = null;
        } else if (self.newFlowerAge > meadow_overlay.DISCOVERY_TIME) self.newFlower = null;
    }

    fn hiveTile(self: *const @This()) grid_mod.Tile {
        return .{ .x = @intCast((self.gridWidth - 1) / 2), .y = @intCast((self.gridHeight - 1) / 2) };
    }

    fn gardenTarget(self: *@This()) ?grid_mod.Tile {
        // Keep brush strokes and controller tile snapping precise.
        if (!(settings.cursorSnap and input.gamepadActive())) {
            const tool = &self.plantMenu;
            if (render_system.pickFlower(&self.world, self.grid.offset, self.grid.scale, input.pointerPos(), @floatCast(clock.time()))) |tile| {
                if (!tool.brushActive() or (tool.erasing() and self.eraserLevel() > 0) or
                    (tool.lastPaintX < 0 and self.witheredAt(tile.x, tile.y))) return tile;
            }
            if (!tool.brushActive() and render_system.hitHive(input.pointerPos())) return self.hiveTile();
        }
        return self.grid.getHoveredTile();
    }

    /// Where the guest's feet touch the ground, in screen space.
    fn guestSpot(self: *const @This()) rl.Vector2 {
        const pos = utils.isoToXY(self.guests.x, self.guests.y, 32, 32, self.grid.offset.x, self.grid.offset.y, self.grid.scale);
        return .{ .x = pos.x + 16 * self.grid.scale, .y = pos.y + 10 * self.grid.scale };
    }

    fn updateGuests(self: *@This(), dt: f32, visible: bool, wet: bool) void {
        const spot = self.guestSpot();
        const reach = @max(18, 11 * self.grid.scale);
        self.guestHovered = visible and self.guests.active != null and !input.pointerInUi() and
            rl.checkCollisionPointCircle(input.pointerPos(), .{ .x = spot.x, .y = spot.y - 7 * self.grid.scale }, reach);
        self.guestNoticed = self.guestHovered and !self.guests.greeted;
        // Visits wait while a menu is open, so nobody leaves unseen.
        if (visible) self.guests.update(dt, self.gridWidth, self.gridHeight, self.guestNoticed);
        // Nobody new drops by during a lesson.
        if (!visible or self.lesson.active() or !self.guests.due()) return;
        var scene: guests.Scene = .{ .season = self.calendar.season(), .night = self.sky.nightFactor() > 0.5, .wet = wet };
        for (self.world.flowerGrowths.items) |growth| {
            if (growth.state >= 4 and !growth.isRotten) scene.blooms[@intFromEnum(growth.flowerType)] +|= 1;
        }
        // Only strangers make the news. Regulars just drop by.
        if (self.guests.invite(&scene, self.gridWidth, self.gridHeight) and self.guests.visits[@intFromEnum(self.guests.active.?)] == 0) self.calendar.log(.guest);
    }

    fn drawGardenTools(self: *@This()) void {
        const previous = self.hoverTile;
        self.hoverTile = null;
        if (self.inMenuContext()) return;
        const greeting = !self.plantMenu.brushActive();
        meadow_overlay.drawGuestBubble(&self.guests, self.guestSpot(), self.grid.scale, self.guestNoticed, !greeting);
        // The guest is in front, so leave the flower behind it alone.
        if (self.guestHovered and greeting) return;
        if (input.pointerInUi()) return;
        const tile = self.gardenTarget() orelse return;
        meadow_overlay.drawClusterHighlight(&self.grid, adjacency.clusterIdAt(tile.x, tile.y));
        if (self.plantMenu.brushActive()) {
            const occupied = self.world.hasFlowerAtGrid(tile.x, tile.y);
            const withered = self.witheredAt(tile.x, tile.y);
            const cost = if (self.plantMenu.flower()) |f| f.stats().plantCost else 0;
            const rested = self.plantMenu.restOn(tile.x, tile.y, clock.frameTime(), !input.confirmDown());
            meadow_overlay.drawBrushCursor(&self.grid, &self.textures, .{
                .brush = self.plantMenu.flower(),
                .showCard = rested and settings.flowerCards != .off,
                .x = tile.x,
                .y = tile.y,
                .valid = self.inMeadow(tile),
                .hits = switch (self.plantMenu.power(self.eraserLevel())) {
                    .plans => withered or meadow_plan.get(tile.x, tile.y) != null,
                    .all => occupied or meadow_plan.get(tile.x, tile.y) != null,
                    .living => occupied and !withered,
                    .withered => withered,
                },
                .withered = withered,
                .timing = meadow_plan.timing(occupied and !withered, self.resources.honey, cost),
                .cost = cost,
            }, self.width, @floatCast(rl.getTime()));
        } else if (settings.flowerCards == .all or patterns.sproutAt(tile.x, tile.y) != null) {
            self.hoverTile = tile;
            if (previous == null or !std.meta.eql(previous.?, tile)) self.hoverSince = clock.time();
            if (clock.time() - self.hoverSince >= 0.32) {
                if (meadow_overlay.drawFlower(&self.world, &self.textures, tile.x, tile.y)) self.book.offer(.wilt);
            }
        }
    }

    pub fn update(self: *@This()) !void {
        if (self.lesson.active() and self.lesson.watch(.{
            .flower = self.plantMenu.flower() != null,
            .brush = self.plantMenu.brushActive(),
            .tree = self.showTree,
            .paper = self.paper != null,
            .market = self.paper == .market,
            .book = self.book.open,
        }, clock.frameTime())) self.audio.playCollect();
        if (!self.inMenuContext()) try self.stageWithered();

        // Skip game updates when paused
        if (self.isPaused or self.lesson.asking()) {
            return;
        }

        const deltaTime = clock.frameTime();
        if (self.cinematic) self.tour.advance(deltaTime);

        self.autosaveTimer += deltaTime;
        if (self.autosaveTimer >= AUTOSAVE_INTERVAL and !self.saveQueue.busy()) {
            self.autosaveProgress() catch |err| std.debug.print("Could not autosave progress: {}\n", .{err});
            self.autosaveTimer = 0;
            steam.pushStats(&self.stats);
        }

        self.resources.updateCooldown(deltaTime);
        self.resources.tickRate(deltaTime);

        // Instant Grow: once unlocked, it fires on its own — whenever the
        // cooldown completes, a random still-growing flower blooms instantly.
        if (self.upgradeTree.hasEffect(.growth_boost_unlock) and self.resources.canUseGrowthBoost()) {
            if (self.pickRandomGrowableFlower()) |flowerEntity| {
                var handler = self.createActionHandler();
                handler.instantGrowFlower(flowerEntity);
            }
        }

        // Cache honey factor once per frame (draw re-uses this — no double lookup).
        self.calendar.tick(deltaTime, self.resources.honeyPerSec);
        if (self.calendar.merchant() or self.calendar.queen() or self.calendar.order >= 20) self.book.reveal(.visitors);
        self.book.expireIrrelevant(self.resources.isAtCapacity(), self.calendar.migration());
        const visible = !self.inMenuContext() and !self.cinematic;
        const challenge = &self.broadcast.challenge;
        const wet = weather.raining(self.sky.timeOfDay());
        if (self.wasWet and !wet) golden.afterRain = true;
        self.wasWet = wet;
        self.updateGuests(deltaTime, visible, wet);
        const wasActive = golden.active;
        // Votes, challenges and golden flowers wait for the end of the tour.
        const teaching = self.lesson.active();
        if (visible and (golden.active or !teaching)) golden.update(deltaTime, self.gridWidth, self.gridHeight, self.broadcast.mode == .regular and challenge.left <= 0);
        if (!wasActive and golden.active and golden.rainbow) self.calendar.log(.rainbow);
        if (!teaching or self.broadcast.mode != .regular or challenge.left > 0) self.broadcast.update(deltaTime, visible and !golden.active, @min(self.cachedBeeCount, @max(1, self.cachedFlowerCount)));
        self.cachedHoneyFactor = self.getBeehiveHoneyFactor() * self.broadcast.honeyFactor() * self.calendar.factor() * self.guests.factor() * queens.honey(self.prestige.queen, self.sky.nightFactor());

        try lifespan_system.update(&self.world, deltaTime);
        try flower_growth_system.update(&self.world, deltaTime, weather.growthFactor(self.sky.timeOfDay()) * self.broadcast.growthFactor() * queens.growth(self.prestige.queen), self.calendar.migration());

        meadow_plan.width = self.gridWidth;
        meadow_plan.height = self.gridHeight;
        adjacency.refresh(&self.world, self.gridWidth, self.gridHeight);
        var frameHoneyGain: f32 = 0;
        var deliveries: usize = 0;
        try bee_ai_system.update(.{
            .world = &self.world,
            .deltaTime = deltaTime,
            .gridOffset = self.grid.offset,
            .gridScale = self.grid.scale,
            .gridWidth = self.gridWidth,
            .gridHeight = self.gridHeight,
            .texturesRef = self.textures,
            .resources = &self.resources,
            .labs = &self.labs,
            .prestige = &self.prestige,
            .honeyFactor = self.cachedHoneyFactor,
            .nightFactor = self.sky.nightFactor(),
            .frameHoneyGain = &frameHoneyGain,
            .deliveries = &deliveries,
        });
        self.calendar.deliveries(deliveries);
        if (visible) challenge.record(deliveries);
        try flower_spawning_system.update(&self.world, deltaTime, self.grid.offset, self.grid.scale, self.gridWidth, self.gridHeight, self.textures);
        if (patterns.takeFound()) |new| {
            self.calendar.log(.hybrid);
            self.newFlower = new;
            self.newFlowerAge = 0;
            self.audio.playPrestige();
        }

        self.cachedBeeCount = @intCast(self.world.bees.total());
        self.cachedFlowerCount = self.world.entityToFlowerGrowth.count();
        self.recountBeeTypes();

        // Lifetime counters feed the achievements and, later, a stats screen.
        self.stats.lifetimeHoney += frameHoneyGain;
        self.stats.superFlowersMerged +|= spawners.takeSuperMerges();
        self.stats.rottenCleared +|= bee_ai_system.takeRottenCleared();
        self.stats.maxBeesAlive = @max(self.stats.maxBeesAlive, @as(u32, @intCast(@min(self.cachedBeeCount, std.math.maxInt(u32)))));
        // "Sticky Situation": time at the cap, reset by any purchase.
        if (self.resources.spendCount != self.lastSpendCount) {
            self.lastSpendCount = self.resources.spendCount;
            self.fullStorageSeconds = 0;
        } else if (self.resources.isAtCapacity()) {
            self.fullStorageSeconds += deltaTime;
        } else {
            self.fullStorageSeconds = 0;
        }
        if (frameHoneyGain > 0) self.firstDelivery = true;
        if (self.firstDelivery and visible and !self.plantMenu.brushActive()) self.introLeft = @max(0, self.introLeft - deltaTime);
        self.harvest.tick(deltaTime, frameHoneyGain > 0, &self.stats, self.harvestCrew, self.harvestSupers);
        self.achievementTimer += deltaTime;
        if (self.achievementTimer >= 0.5) {
            self.achievementTimer = 0;
            self.evaluateAchievements();
        }

        if (frameHoneyGain > 0) {
            const centerX: f32 = @floatFromInt((self.gridWidth - 1) / 2);
            const centerY: f32 = @floatFromInt((self.gridHeight - 1) / 2);
            try self.floatingTexts.delivery(centerX, centerY, frameHoneyGain, self.compactHud);
            self.audio.playCollect();
        }
        self.floatingTexts.update(deltaTime);
        self.ambient.update(deltaTime, self.width, self.height);

        try self.world.processDestroyQueue();
    }

    pub fn draw(self: *@This()) !void {
        rl.beginDrawing();
        defer rl.endDrawing();
        defer perf.endDraw();
        // Before any camera: a render target replaces the projection.
        self.grid.bake();
        // The whole frame (world + UI) draws in logical pixels; the camera
        // zooms it up to the real resolution.
        ui_scale.begin();
        defer ui_scale.end();
        defer if (!self.cinematic) input.drawCursor();

        rl.clearBackground(theme.CatppuccinMocha.Color.base);

        // The tree and prestige views cover the whole window, so the meadow
        // and HUD underneath would be drawn for nothing (the meadow keeps
        // simulating in update() regardless).
        if (self.inMenuContext() or self.cinematic) {
            self.dock.dismiss();
            // A cost belongs to the meadow, never to a menu opened just after it.
            self.floatingTexts.screenItems.clearRetainingCapacity();
        }
        if (self.book.open) {
            switch (handbook_view.draw(&self.book, &self.textures, self.width, self.height, self.resources.honey, self.achievementTracker.unlockedCount(), achievements.COUNT, self.unreadDiscovery)) {
                .stay => {},
                .close => self.closeBook(),
                .hint => |flower| if (patterns.buyHint(flower, &self.resources)) self.audio.playShopBuy(),
                .discoveries => {
                    self.book.open = false;
                    self.book.inDiscoveries = true;
                    self.showDiscoveries = true;
                },
            }
            return;
        }
        const fullScreenView = self.showTree or self.showPrestigeDialog or self.showDiscoveries;
        if (!fullScreenView) {
            // Cozy animated sky behind everything.
            self.sky.drawBackground(self.width, self.height);

            {
                // Only the meadow moves. Keep the sky, weather and UI in screen space.
                if (self.cinematic) {
                    ui_scale.end();
                    rl.beginMode2D(self.tour.camera(self.width, self.height, ui_scale.factor));
                }
                defer if (self.cinematic) {
                    rl.endMode2D();
                    ui_scale.begin();
                };
                var viewGrid = self.grid;
                const interactive = !self.cinematic and !self.inspecting;
                viewGrid.debug = viewGrid.debug and interactive;
                const terrainTint = seasonal.tint(&self.calendar, self.sky.worldTint());
                seasonal.village(&self.calendar, viewGrid.width, viewGrid.offset, viewGrid.scale, viewGrid.tileTexture, terrainTint);
                viewGrid.draw(terrainTint);

                const aura = self.upgradeTree.level(upgrade_tree.AURA_ID);
                const hive = @import("meadow_art.zig").Hive.fromLevels(
                    self.upgradeTree.level(upgrade_tree.STORAGE_ID),
                    self.upgradeTree.level(upgrade_tree.HONEY_DOUBLER_ID),
                    aura,
                    self.stats.prestigeCount,
                );
                const tile = self.hiveTile();
                var hover = if (interactive and !self.inMenuContext() and !input.pointerInUi()) self.gardenTarget() else null;
                if (self.plantMenu.brushActive() and hover != null and std.meta.eql(hover.?, tile)) hover = null;
                try render_system.draw(&self.world, self.grid.offset, self.grid.scale, self.sky.worldTint(), aura, self.labs.auraReach, hive, &self.textures, hover);

                const hiveCenter = self.tileCenter(tile.x, tile.y);
                seasonal.visitors(&self.calendar, hiveCenter, self.grid.scale, self.textures.bee);
                if (interactive) meadow_overlay.drawSprouts(&self.grid, @floatCast(clock.time()));
                meadow_overlay.drawGuest(&self.guests, self.guestSpot(), self.grid.scale, self.sky.worldTint(), interactive and !self.inMenuContext(), self.guestNoticed and !self.plantMenu.brushActive());
                if (interactive) self.floatingTexts.draw(self.grid.offset, self.grid.scale);
                if (interactive and self.hiveClickStreak > 0 and clock.time() < self.hiveBuzzUntil and !self.inMenuContext()) {
                    meadow_overlay.drawHiveBuzz(hiveCenter, self.grid.scale, self.hiveClickStreak);
                }
            }

            // Ambient day/night light wash + vignette over the whole meadow.
            self.sky.drawAmbientOverlay(self.width, self.height);

            // Sun/moon on top of the wash so they stay bright and crisp.
            self.sky.drawCelestial(self.width, self.height);

            // Floating pollen dust / fireflies over the light wash so they glow.
            self.ambient.draw(self.sky.nightFactor(), settings.effectDivisor());
            seasonal.draw(&self.calendar, self.width, self.height, settings.effectDivisor());
            const phase = self.sky.timeOfDay();
            if (weather.raining(phase)) {
                if (self.calendar.season() == .winter) seasonal.flurry(self.width, self.height, settings.effectDivisor()) else weather.draw(self.width, self.height, @floatCast(clock.time()), settings.effectDivisor());
            }
            if (self.cinematic) return;
            if (self.inspecting) {
                newspaper.inspect(self);
                return;
            }
            if (self.paper) |*page| {
                self.isDragging = false;
                const action = newspaper.draw(self, page);
                if (self.lessonInPaper()) self.lessonAction(ui.lesson_view.ribbon(&self.lesson, self.width, self.height));
                if (action != .stay) {
                    if (action == .find) self.focusFlower();
                    self.paper = null;
                    self.calendar.away = 0;
                    self.waitForWorldRelease = true;
                }
                return;
            }
            const sideCtx = ui.ActionHudContext{
                .calendar = &self.calendar,
                .affordable = self.upgradeTree.affordableCount(self.resources.honey, self.prestige.costMul(), self.stats.prestigeCount),
                .screenWidth = self.width,
                .screenHeight = self.height,
                .resources = &self.resources,
                .beeTypeCounts = self.cachedBeeTypeCounts,
                .discoveries = self.achievementTracker.unlockedCount(),
                .discoveriesTotal = achievements.COUNT,
                .treeState = &self.upgradeTree,
                .prestige = &self.prestige,
                .textures = &self.textures,
                .prestigeCostMul = self.prestige.costMul(),
                .inputEnabled = !self.inMenuContext(),
                .compact = self.compactHud,
                .busyFooter = self.achievementToasts.active() or self.introLeft > 0 or self.book.hint != null or self.grid.isPanned(),
            };
            if (sideCtx.inputEnabled) {
                if (!self.compactHud and newspaper.launcher(self, ui.action_hud.statusWidth)) self.openPaper();
                if (ui.action_hud.drawEvents(sideCtx, &self.broadcast)) self.focusFlower();
            }

            if (!self.dock.shop) self.drawGardenTools();
            self.collectBox = null;
            if (sideCtx.inputEnabled) {
                if (!self.dock.shop and !self.lesson.active() and self.introLeft <= 0 and !self.plantMenu.brushActive() and !self.achievementToasts.active() and !self.grid.isPanned() and !golden.active and self.broadcast.mode == .regular and self.broadcast.challenge.left <= 0) {
                    if (self.resources.isAtCapacity() and self.upgradeTree.canBuy(upgrade_tree.findNode(upgrade_tree.STORAGE_ID).?, self.stats.prestigeCount)) self.book.offer(.storage);
                    if (self.calendar.migration()) self.book.offer(.seasons);
                    if (handbook_view.tip(&self.book, self.width, self.footer() - 14, if (self.compactHud) 14 else 254, clock.frameTime())) |page| self.openBook(page);
                }
                if (!self.dock.shop and (self.plantMenu.brushActive() or !self.achievementToasts.active()) and meadow_overlay.guidance(self.width, self.footer(), self.introLeft > 0 and !self.plantMenu.brushActive(), self.firstDelivery, self.grid.isPanned(), self.compactHud)) self.recenterHive();
                if (golden.active) self.collectBox = meadow_overlay.collectHint(self.tileCenter(golden.x, golden.y), self.grid.scale, self.width, self.height, self.resources.isAtCapacity());
            }

            self.drawLesson();

            // Draw HUD (reuses this frame's cached factor)
            const honeyFactor = self.cachedHoneyFactor;
            const night = self.sky.nightFactor();
            if (self.hud.draw(&self.resources, honeyFactor, night, bee_ai_system.nightHoneyMul(night), self.width, !self.inMenuContext(), &self.upgradeTree, self.prestige.costMul(), self.stats.prestigeCount, self.compactHud)) {
                try self.purchaseUpgrade(upgrade_tree.STORAGE_ID);
            }

            // Draw the floating action HUD (bee column, tree button, passives)
            const sideAction = if (self.compactHud) self.dock.draw(sideCtx, self.plantMenu.brushActive(), self.unreadDiscovery) else ui.action_hud.draw(sideCtx);
            switch (sideAction) {
                .none => {},
                .toggle_shop => self.dock.toggleShop(),
                .open_garden => {
                    self.dock.dismiss();
                    self.isDragging = false;
                    // The expanded column keeps its button while painting.
                    if (self.plantMenu.brushActive()) self.plantMenu.dropBrush() else self.takeBrush();
                    self.waitForWorldRelease = true;
                },
                .open_book => self.openBook(self.book.hint orelse self.book.page),
                .open_paper => self.openPaper(),
                .pause => self.pause(),
                .open_tree => {
                    self.showTree = true;
                    ui.tree_view.open();
                },
                .open_prestige => {
                    ui.prestige_view.open();
                    self.showPrestigeDialog = true;
                },
                .open_discoveries => self.showDiscoveries = true,
                .buy_storage => try self.purchaseUpgrade(upgrade_tree.STORAGE_ID),
                .buy => |b| {
                    var handler = self.createActionHandler();
                    const honeyBefore = self.resources.honey;
                    const milestoneBefore = self.milestoneMulFor(b.action);
                    var delta: i32 = 0;
                    // Bulk buy: repeat until the quantity is met or honey runs out.
                    var n: u32 = 0;
                    while (n < b.qty) : (n += 1) {
                        const result = try handler.handleBuy(b.action);
                        if (result.beeCountDelta == 0) break;
                        delta += result.beeCountDelta;
                    }
                    try self.spawnSpendFeedback(honeyBefore);
                    if (delta != 0) {
                        self.cachedBeeCount = @intCast(@as(i64, @intCast(self.cachedBeeCount)) + delta);
                    }
                    if (delta > 0) {
                        self.lesson.hired();
                        self.largestPurchase = @max(self.largestPurchase, @as(u32, @intCast(delta)));
                        self.celebrateMilestone(b.action, milestoneBefore);
                    }
                },
            }
            if (!self.inMenuContext()) {
                if (self.plantMenu.brushActive()) self.drawTray();
                self.floatingTexts.drawScreen();
                self.drawNewFlower();
            }
        }

        if (self.showDiscoveries) {
            self.unreadDiscovery = false;
            if (ui.discoveries_view.draw(.{ .screenWidth = self.width, .screenHeight = self.height, .tracker = &self.achievementTracker, .stats = &self.stats, .harvestCrew = self.harvestCrew, .harvestSupers = self.harvestSupers }) == .close) self.closeDiscoveries();
        }
        if (self.showPrestigeDialog) {
            try self.drawAndHandlePrestigeDialog();
        }

        if (self.showTree) {
            const strip: f32 = if (self.lesson.step == .tree) ui.lesson_view.strip else 0;
            if (strip > 0) {
                rl.drawRectangleRec(rl.Rectangle.init(0, self.height - strip, self.width, strip), theme.Ui.mantle);
                self.lessonAction(ui.lesson_view.ribbon(&self.lesson, self.width, self.height));
            }
            const treeCtx = ui.TreeContext{
                .screenWidth = self.width,
                .screenHeight = self.height - strip,
                .state = &self.upgradeTree,
                .resources = &self.resources,
                .textures = &self.textures,
                .prestigeCostMul = self.prestige.costMul(),
                .ascensions = self.stats.prestigeCount,
                .hasPrestige = self.prestige.hasUnlockedPrestige,
            };
            const treeAction = ui.tree_view.draw(treeCtx);
            switch (treeAction) {
                .none => {},
                .close => self.showTree = false,
                .prestige => {
                    ui.prestige_view.open();
                    self.showTree = false;
                    self.showPrestigeDialog = true;
                    self.returnToTree = true;
                },
                .purchase => |nid| {
                    const before = self.upgradeTree.level(nid);
                    try self.purchaseUpgrade(nid);
                    if (self.upgradeTree.level(nid) > before) ui.tree_view.flashNode(nid);
                },
            }
        }

        // Dev FPS/frametime/entity readout, hidden by default. BT_SHOW_DEBUG
        // or a -Dshow_debug build enables it. (frameTime is still computed
        // below for metrics.)
        if (self.showDebug) {
            const fpsX = @as(i32, @intFromFloat(self.width - 190));
            rl.drawFPS(fpsX, 10);
            text.draw(rl.textFormat("%.2f ms", .{rl.getFrameTime() * 1000.0}), fpsX, 30, 20, rl.Color.white);
            text.draw(rl.textFormat("bees %d", .{@as(c_int, @intCast(@min(self.cachedBeeCount, std.math.maxInt(c_int))))}), fpsX, 52, 20, rl.Color.white);
            text.draw(rl.textFormat("flowers %d", .{@as(c_int, @intCast(@min(self.cachedFlowerCount, std.math.maxInt(c_int))))}), fpsX, 74, 20, rl.Color.white);
            text.draw(rl.textFormat("sim %d", .{@as(c_int, @intCast(@min(self.world.bees.list.len, std.math.maxInt(c_int))))}), fpsX, 96, 20, rl.Color.white);
        }

        // Ascend flash: a pink wash that snaps in on prestige and fades out
        // over the fresh meadow (quadratic so it lingers briefly, then clears).
        if (self.prestigeFlash > 0) {
            self.prestigeFlash = @max(0, self.prestigeFlash - clock.frameTime());
            const t = self.prestigeFlash / PRESTIGE_FLASH_TIME;
            const pink = theme.CatppuccinMocha.Color.pink;
            rl.drawRectangle(0, 0, @intFromFloat(self.width), @intFromFloat(self.height), rl.Color.init(pink.r, pink.g, pink.b, @intFromFloat(235 * t * t)));
        }

        // Never cover the active brush or the opened shop with a toast.
        if (self.canShowToast()) {
            self.achievementToasts.update(clock.frameTime());
            self.achievementToasts.draw(self.width, self.footer());
        }

        if (self.lesson.asking()) switch (ui.lesson_view.question(self.width, self.height)) {
            .none => {},
            .yes => self.startTour(),
            .no => {
                self.lesson.go(.off);
                self.waitForWorldRelease = true;
            },
        };

        // Draw pause menu
        if (self.showPauseMenu) {
            if (self.showOptions) {
                self.drawAndHandleOptions();
            } else {
                const action = ui.pause_menu.draw(self.width, self.height);
                switch (action) {
                    .book => self.openBook(self.book.hint orelse self.book.page),
                    .continue_game => self.unpause(),
                    .exit_game => {
                        self.shouldExit = true;
                    },
                    .options => self.openOptions(),
                    .newspaper => {
                        self.unpause();
                        self.openPaper();
                    },
                    // The run stays loaded in memory, so Continue on the
                    // title resumes it; New Game wipes it as usual.
                    .title_screen => {
                        self.saveProgress() catch |err| std.debug.print("Could not save progress: {}\n", .{err});
                        self.hasSavedGame = true;
                        self.showPauseMenu = false;
                        self.isPaused = false;
                        self.state = .title_screen;
                    },
                    .none => {},
                }
            }
        }

        // Log metrics
        const fps: f32 = @floatFromInt(rl.getFPS());
        self.metrics.log(fps, rl.getFrameTime() * 1000.0, self.cachedBeeCount, self.cachedFlowerCount);
    }

    /// Sweep the whole grid for 2x2 same-type blocks and merge them. Used when
    /// the Super Flowers node is purchased, so existing arrangements pay off
    /// immediately instead of waiting for the next spawn next to them.
    fn mergeExistingSuperBlocks(self: *@This()) !void {
        for (0..self.gridWidth) |i| {
            for (0..self.gridHeight) |j| {
                _ = try spawners.tryMergeSuperFlower(&self.world, @intCast(i), @intCast(j));
            }
        }
    }

    /// Bee positions are screen-space; whenever the world shifts under them
    /// (pan, resize, grid growth) they must be carried by the same delta.
    fn translateBees(self: *@This(), delta: rl.Vector2) void {
        self.world.bees.translate(delta);
    }

    /// Stretch every living bee's lifespan (Bee Vitality purchase / load).
    fn multiplyBeeLifespans(self: *@This(), factor: f32) void {
        self.world.bees.multiplyLifespans(factor);
    }

    /// Refresh the per-type owned-bee counts shown on the shop cards (the
    /// whole colony, dormant bees included).
    fn recountBeeTypes(self: *@This()) void {
        for (self.world.bees.population, 0..) |n, i| self.cachedBeeTypeCounts[i] = n;
    }

    /// If honey was spent since `honeyBefore` (a purchase just succeeded),
    /// float a red "-cost" up from the cursor so the click visibly landed.
    fn spawnSpendFeedback(self: *@This(), honeyBefore: f32) !void {
        const spent = honeyBefore - self.resources.honey;
        if (spent <= 0) return;
        const mouse = input.pointerPos();
        const bottom = if (self.compactHud) self.footer() - 30 else self.height;
        try self.floatingTexts.spawnScreen(std.math.clamp(mouse.x, 44, self.width - 44), std.math.clamp(mouse.y - 14, 80, bottom), -spent);
    }

    fn createActionHandler(self: *@This()) actions.ActionHandler {
        return actions.ActionHandler{
            .world = &self.world,
            .resources = &self.resources,
            .grid = &self.grid,
        };
    }

    fn getBeehiveHoneyFactor(self: *@This()) f32 {
        var handler = self.createActionHandler();
        return handler.getBeehiveHoneyFactor();
    }

    /// Uniformly random flower that hasn't fully bloomed yet, or null.
    fn pickRandomGrowableFlower(self: *@This()) ?u32 {
        var count: usize = 0;
        var it = self.world.iterateFlowers();
        while (it.next()) |entity| {
            if (self.world.getFlowerGrowth(entity)) |growth| {
                if (growth.state < 4) count += 1;
            }
        }
        if (count == 0) return null;

        var pick = rl.getRandomValue(0, @intCast(count - 1));
        it = self.world.iterateFlowers();
        while (it.next()) |entity| {
            if (self.world.getFlowerGrowth(entity)) |growth| {
                if (growth.state < 4) {
                    if (pick == 0) return entity;
                    pick -= 1;
                }
            }
        }
        return null;
    }

    fn closePrestige(self: *@This()) void {
        self.showPrestigeDialog = false;
        self.showTree = self.returnToTree;
        self.returnToTree = false;
        if (self.showTree) ui.tree_view.open();
    }

    fn drawAndHandlePrestigeDialog(self: *@This()) !void {
        const ascendUnlocked = self.upgradeTree.hasEffect(.prestige_unlock);
        const action = ui.prestige_view.draw(.{
            .screenWidth = self.width,
            .screenHeight = self.height,
            .prestige = &self.prestige,
            .textures = &self.textures,
            .ascendUnlocked = ascendUnlocked,
        });
        switch (action) {
            .none => {},
            .close => self.closePrestige(),
            .confirm => |choice| {
                if (!ascendUnlocked) return;
                self.returnToTree = false;
                try self.doPrestige(choice.gain, choice.queen);
                self.showPrestigeDialog = false;
            },
            // Same gate as Ascend: the Royal Shop only sells to a run that
            // owns the Prestige node, so a huge first run can't bank jelly
            // and buy out the shop the moment run two starts.
            .buy => |item| if (ascendUnlocked) try self.buyShopItem(item),
        }
    }

    fn doPrestige(self: *@This(), gain: u64, queen: queens.Queen) !void {
        self.prestige.queen = queen;
        self.prestige.drawSeed = @intCast(rl.getRandomValue(0, 1_000_000_000));
        self.prestige.resetRun(gain);
        // Royal jelly alone can't recover the run count (sqrt-based), so
        // prestiges are counted here.
        self.stats.prestigeCount +|= 1;
        try self.resetRun();
        self.prestigeFlash = PRESTIGE_FLASH_TIME;
        self.audio.playPrestige();
        // Prestige is rare and irreversible: persist right away rather than
        // waiting for the autosave.
        self.saveProgress() catch |err| std.debug.print("Could not save after prestige: {}\n", .{err});
    }

    /// Spend Royal Jelly on a shop perk and apply whatever part of it can
    /// land in the current run immediately (the rest applies on every reset
    /// via applyShopStart).
    fn buyShopItem(self: *@This(), item: prestige_mod.ShopItem) !void {
        if (!self.prestige.buyShop(item)) return;
        ui.prestige_view.flashRow(item);
        self.audio.playShopBuy();
        switch (item) {
            .royal_meadow => try self.expandGrid(),
            .busy_bees => try self.spawnExtraBees(prestige_mod.BEES_PER_BUSY_LEVEL),
            .royal_retinue => try self.unlockRetinue(),
            .wholesale_contract => ui.action_hud.setShopTier(self.prestige.shopLevel(.wholesale_contract)),
            .royal_blood, .prism_genetics, .queens_blessing, .jelly_refinery => {},
            .queens_count => bee_ai_system.milestonesUnlocked = true,
        }
        self.saveProgress() catch |err| std.debug.print("Could not save shop purchase: {}\n", .{err});
    }

    /// Royal Shop perks that shape the start of every run.
    fn applyShopStart(self: *@This()) !void {
        for (0..self.prestige.shopLevel(.royal_meadow)) |_| try self.expandGrid();
        try self.spawnExtraBees(prestige_mod.BEES_PER_BUSY_LEVEL * @as(u32, self.prestige.shopLevel(.busy_bees)));
        if (self.prestige.shopLevel(.royal_retinue) > 0) try self.unlockRetinue();
        ui.action_hud.setShopTier(self.prestige.shopLevel(.wholesale_contract));
        bee_ai_system.milestonesUnlocked = self.prestige.shopLevel(.queens_count) > 0;
    }

    fn spawnExtraBees(self: *@This(), count: u32) !void {
        for (0..count) |_| {
            _ = try spawners.spawnBee(&self.world, &self.grid);
        }
        self.cachedBeeCount = @intCast(self.world.bees.total());
        self.recountBeeTypes();
    }

    /// Grant the three bee-unlock nodes; they carry no effect beyond the
    /// tree flag, so setting the level is the whole purchase.
    fn unlockRetinue(self: *@This()) !void {
        for (&upgrade_tree.NODES) |*node| {
            switch (node.effect) {
                .bee_unlock_swift, .bee_unlock_efficient, .bee_unlock_gardener => {
                    if (!self.upgradeTree.isPurchased(node.id)) try self.upgradeTree.setLevel(node.id, 1);
                },
                else => {},
            }
        }
    }

    /// Wipe everything, including prestige, and overwrite the save on disk.
    /// Lifetime stats and achievements are profile-level (like Steam's) and
    /// deliberately survive.
    fn startNewGame(self: *@This()) !void {
        self.prestige = .{ .drawSeed = @intCast(rl.getRandomValue(0, 1_000_000_000)) };
        self.calendar = .{};
        self.guests = .{};
        patterns.reset();
        try self.resetRun();
        self.hasSavedGame = false;
        self.introLeft = 8;
        self.offerTour();
        self.saveProgress() catch |err| std.debug.print("Could not save new game: {}\n", .{err});
    }

    /// Tear down the world and restore a fresh run (keeps prestige state).
    fn resetRun(self: *@This()) !void {
        ui.tree_view.resetView();
        self.book.resetRun();
        self.dock.dismiss();
        self.calendar = .{ .reputation = self.calendar.reputation };
        self.guests.resetRun();
        self.introLeft = 0;
        self.hoverTile = null;
        self.firstDelivery = false;
        self.collectBox = null;
        self.inspectedSlot = 0;
        self.inspecting = false;
        self.broadcast = .{};
        golden.reset();
        self.wasWet = false;
        self.waitForWorldRelease = false;
        self.harvest = .{};
        self.harvestSupers = 0;
        self.harvestCrew = @splat(0);
        meadow_plan.reset();
        patterns.forget();
        self.newFlower = null;
        adjacency.invalidate();
        self.plantMenu = .{};
        // Reset world: full teardown + respawn
        self.world.deinit();
        self.world = World.init(self.allocator);

        // Module-level caches hold stale entity IDs across the rebuild.
        bee_ai_system.resetCaches();
        render_system.resetCaches();

        self.gridWidth = INITIAL_GRID_WIDTH;
        self.gridHeight = INITIAL_GRID_HEIGHT;
        self.grid.width = INITIAL_GRID_WIDTH;
        self.grid.height = INITIAL_GRID_HEIGHT;
        self.grid.fitToViewport();

        _ = try spawners.spawnBeehive(&self.world, &self.textures, INITIAL_GRID_WIDTH, INITIAL_GRID_HEIGHT);
        for (0..INITIAL_GRID_WIDTH) |i| {
            for (0..INITIAL_GRID_HEIGHT) |j| {
                if (i == (INITIAL_GRID_WIDTH - 1) / 2 and j == (INITIAL_GRID_HEIGHT - 1) / 2) continue;
                if (rl.getRandomValue(1, 100) <= FLOWER_SPAWN_CHANCE) {
                    _ = try spawners.spawnRandomFlower(&self.world, &self.textures, @intCast(i), @intCast(j));
                }
            }
        }
        for (0..8) |_| {
            _ = try spawners.spawnBee(&self.world, &self.grid);
        }

        self.resources = Resources.init();
        self.labs = .{};

        self.upgradeTree.deinit();
        self.upgradeTree = upgrade_tree.State.init(self.allocator);
        spawners.superFlowersUnlocked = false;
        // Prestige survives run resets, so bee prices pick up the new
        // multiplier here (doPrestige bumps royalJelly before calling us).
        spawners.beeCostMul = self.prestige.costMul();
        bee_ai_system.gardenerPlantChance = bee_ai_system.GARDENER_BASE_CHANCE;
        bee_ai_system.gardenerCompost = false;
        bee_ai_system.gardenerSweep = false;
        bee_ai_system.gardenerSow = false;
        bee_ai_system.nightPenaltyScale = 1.0;
        bee_ai_system.beeSpeedMul = 1.0;
        bee_ai_system.bagCapacity = 1;
        bee_ai_system.trainingLevel = @splat(0);
        flower_growth_system.growthMul = 1.0;
        spawners.beeLifespanMul = 1.0;
        lifespan_system.rotChancePercent = lifespan_system.ROT_CHANCE_PERCENT;
        ui.action_hud.setBulkTier(0);
        try self.applyShopStart();

        self.cachedBeeCount = @intCast(self.world.bees.total());
        self.cachedFlowerCount = self.world.entityToFlowerGrowth.count();
        self.recountBeeTypes();
        self.floatingTexts.items.clearRetainingCapacity();
        // The respawn above may merge random blocks; those aren't the player's.
        _ = spawners.takeSuperMerges();
        _ = bee_ai_system.takeRottenCleared();
        self.hiveClickStreak = 0;
        self.fullStorageSeconds = 0;
        self.lastSpendCount = self.resources.spendCount;
    }

    // ---- achievements ------------------------------------------------------

    /// Sample the rules' inputs and unlock whatever newly qualifies.
    fn evaluateAchievements(self: *@This()) void {
        var superAlive: u32 = 0;
        var superTypes = [_]bool{false} ** components.FlowerType.count;
        var it = self.world.iterateFlowers();
        while (it.next()) |entity| {
            const growth = self.world.getFlowerGrowth(entity) orelse continue;
            if (!growth.isSuper or growth.isRotten) continue;
            superAlive += 1;
            const flowerIndex = @intFromEnum(growth.flowerType);
            if (flowerIndex < superTypes.len) superTypes[flowerIndex] = true;
        }
        var beeTypes: [4]u32 = undefined;
        for (self.cachedBeeTypeCounts, 0..) |n, i| beeTypes[i] = @intCast(@min(n, std.math.maxInt(u32)));

        self.harvestSupers = superAlive;
        self.harvestCrew = beeTypes;
        var varieties: u8 = 0;
        for (superTypes) |alive| varieties += @intFromBool(alive);
        const snapshot = achievements.Snapshot{
            .stats = self.stats,
            .beesAlive = @intCast(@min(self.cachedBeeCount, std.math.maxInt(u32))),
            .beeTypeCounts = beeTypes,
            .superFlowersAlive = superAlive,
            .superTypesAlive = superTypes[0..3].*,
            .superVarieties = varieties,
            .availableJelly = @intCast(@min(self.prestige.availableJelly(), std.math.maxInt(u32))),
            .largestPurchase = self.largestPurchase,
            .allOneShotNodesOwned = self.upgradeTree.allOneShotsOwned(),
            .gridRingLevel = self.upgradeTree.level(10),
            .nightShiftLevel = self.upgradeTree.level(upgrade_tree.NIGHT_SHIFT_ID),
            .hiveClickStreak = self.hiveClickStreak,
            .fullStorageSeconds = self.fullStorageSeconds,
        };
        self.largestPurchase = 0;

        var fresh: [achievements.COUNT]achievements.Id = undefined;
        const unlocked = self.achievementTracker.evaluate(&snapshot, &fresh);
        for (unlocked) |id| self.onAchievementUnlocked(id);
        if (unlocked.len > 0) {
            steam.pushStats(&self.stats);
            // Make the background autosave due now: the next unpaused frame
            // captures it, or the first one after a running write finishes.
            self.autosaveTimer = AUTOSAVE_INTERVAL;
        }
    }

    fn onAchievementUnlocked(self: *@This(), id: achievements.Id) void {
        const d = achievements.def(id);
        std.debug.print("[achievements] unlocked {s} ({s})\n", .{ d.api, d.name_en });
        steam.unlockAchievement(d.api);
        self.achievementToasts.push(id);
        self.unreadDiscovery = true;
        self.calendar.achievement = if (locale.current() == .portuguese_br) d.name_pt else d.name_en;
        self.calendar.log(.award);
        self.calendar.celebration = 2;
        self.audio.playShopBuy();
    }

    /// Re-assert every locally unlocked achievement and the stat mirror.
    /// Unlocks earned offline (or before the Steam build) land on the
    /// profile the first time the game runs connected. SetAchievement is
    /// idempotent, so this is safe on every launch.
    fn syncAchievementsToSteam(self: *@This()) void {
        if (!steam.isConnected()) return;
        for (&achievements.DEFS) |*d| {
            if (self.achievementTracker.isUnlocked(d.id)) steam.unlockAchievement(d.api);
        }
        steam.pushStats(&self.stats);
    }

    /// Largest meadow the bee simulation is sized for (bees.SIM_CAP covers
    /// its flower claim slots); Grid Ring grows with ascension, so guard it.
    pub const MAX_GRID_SIZE: usize = 127;

    fn expandGrid(self: *@This()) !void {
        if (self.gridWidth + 2 > MAX_GRID_SIZE or self.gridHeight + 2 > MAX_GRID_SIZE) return;
        const oldOffset = self.grid.offset;

        meadow_plan.shift(1, 1);
        patterns.forget();
        if (self.newFlower) |*new| {
            new.x += 1;
            new.y += 1;
        }
        self.plantMenu.dropBrush();
        self.gridWidth += 2;
        self.gridHeight += 2;
        self.grid.width = self.gridWidth;
        self.grid.height = self.gridHeight;
        self.grid.updateOffset();

        // Shift all existing grid positions by +1,+1 so old center aligns with new center
        var gpIt = self.world.entityToGridPosition.iterator();
        while (gpIt.next()) |entry| {
            const gp = &self.world.gridPositions.items[entry.value_ptr.*];
            gp.x += 1.0;
            gp.y += 1.0;
        }
        // The grid→flower registry's integer keys are now stale — rebuild it.
        // (Previously skipped, which left every tile lookup after an expansion
        // off by one diagonal.)
        self.world.rebuildFlowerRegistry();

        // Shift cached target coords on locked bees so they don't chase stale tiles.
        self.world.bees.shiftTargets(1.0, 1.0);

        // Cached beehive grid coords shifted — invalidate so caches refresh.
        bee_ai_system.resetCaches();
        render_system.resetCaches();

        // Shift bee pixel positions by the grid offset delta
        self.translateBees(.{
            .x = self.grid.offset.x - oldOffset.x,
            .y = self.grid.offset.y - oldOffset.y,
        });

        // Spawn flowers on new outer ring (30% chance per tile, keep existing center)
        const maxX = self.gridWidth - 1;
        const maxY = self.gridHeight - 1;
        for (0..self.gridWidth) |i| {
            if (rl.getRandomValue(1, 100) <= FLOWER_SPAWN_CHANCE) {
                _ = try spawners.spawnRandomFlower(&self.world, &self.textures, @intCast(i), 0);
            }
            if (rl.getRandomValue(1, 100) <= FLOWER_SPAWN_CHANCE) {
                _ = try spawners.spawnRandomFlower(&self.world, &self.textures, @intCast(i), @intCast(maxY));
            }
        }
        for (1..maxY) |j| {
            if (rl.getRandomValue(1, 100) <= FLOWER_SPAWN_CHANCE) {
                _ = try spawners.spawnRandomFlower(&self.world, &self.textures, 0, @intCast(j));
            }
            if (rl.getRandomValue(1, 100) <= FLOWER_SPAWN_CHANCE) {
                _ = try spawners.spawnRandomFlower(&self.world, &self.textures, @intCast(maxX), @intCast(j));
            }
        }

        self.cachedFlowerCount = self.world.entityToFlowerGrowth.count();
    }

    fn purchaseUpgrade(self: *@This(), nodeId: upgrade_tree.NodeId) !void {
        const node = upgrade_tree.findNode(nodeId) orelse return;
        if (!self.upgradeTree.canBuy(node, self.stats.prestigeCount)) return;
        if (!self.resources.spendHoney(self.upgradeTree.nextCost(node, self.prestige.costMul()))) return;

        switch (node.effect) {
            .honey_factor_mul => {
                var it = self.world.entityToBeehive.keyIterator();
                if (it.next()) |e| {
                    if (self.world.getBeehive(e.*)) |bh| bh.honeyConversionFactor *= node.value;
                }
            },
            // Capacity scales with level so storage keeps pace with honey growth.
            .storage_add => self.resources.honeyCapacity += node.value * std.math.pow(f32, upgrade_tree.STORAGE_CAPACITY_GROWTH, @floatFromInt(self.upgradeTree.level(nodeId))),
            .growth_cd_sub => self.resources.growthBoostMaxCooldown = @max(2.0, self.resources.growthBoostMaxCooldown - node.value),
            .bee_unlock_worker, .bee_unlock_swift, .bee_unlock_efficient, .bee_unlock_gardener => {},
            .gardener_chance => bee_ai_system.gardenerPlantChance = bee_ai_system.gardenerChanceForLevel(self.upgradeTree.level(nodeId) + 1),
            .gardener_compost => {
                bee_ai_system.gardenerCompost = true;
                bee_ai_system.gardenerSweep = true;
            },
            .gardener_sow => bee_ai_system.gardenerSow = true,
            .night_penalty_sub => bee_ai_system.nightPenaltyScale = bee_ai_system.nightPenaltyScaleForLevel(self.upgradeTree.level(nodeId) + 1),
            .bee_speed_mul => bee_ai_system.beeSpeedMul = bee_ai_system.beeSpeedMulForLevel(self.upgradeTree.level(nodeId) + 1),
            .bee_carry_add => bee_ai_system.bagCapacity = bee_ai_system.bagCapacityForLevel(self.upgradeTree.level(nodeId) + 1),
            .bee_training => {
                if (upgrade_tree.trainingType(nodeId)) |t| bee_ai_system.trainingLevel[t] = self.upgradeTree.level(nodeId) + 1;
            },
            .bulk_buy_tier => ui.action_hud.setBulkTier(self.upgradeTree.level(nodeId) + 1),
            .flower_growth_mul => flower_growth_system.growthMul = flower_growth_system.growthMulForLevel(self.upgradeTree.level(nodeId) + 1),
            .bee_lifespan_mul => {
                spawners.beeLifespanMul = spawners.beeLifespanMulForLevel(self.upgradeTree.level(nodeId) + 1);
                // Already-living bees benefit too, so the purchase lands
                // immediately instead of only on the next generation.
                self.multiplyBeeLifespans(spawners.BEE_LIFESPAN_PER_LEVEL);
            },
            .rot_chance_sub => lifespan_system.rotChancePercent = lifespan_system.rotChanceForLevel(self.upgradeTree.level(nodeId) + 1),
            .grid_expand => try self.expandGrid(),
            // +1 because the level is bumped after this switch.
            .lab_aura => {
                self.labs.auraMul = labs.auraMultiplierForLevel(self.upgradeTree.level(nodeId) + 1);
                self.labs.auraReach = labs.auraReachForLevel(self.upgradeTree.level(upgrade_tree.AURA_REACH_ID));
            },
            .aura_reach => self.labs.auraReach = labs.auraReachForLevel(self.upgradeTree.level(nodeId) + 1),
            .prestige_unlock => self.prestige.hasUnlockedPrestige = true,
            .growth_boost_unlock => {}, // gate checked via hasEffect at usage
            .flower_removal_unlock => {},
            .super_flower_unlock => {
                spawners.superFlowersUnlocked = true;
                // Reward blocks the player already laid out: merge them now.
                try self.mergeExistingSuperBlocks();
            },
        }

        try self.upgradeTree.markPurchased(nodeId);
        switch (node.effect) {
            .super_flower_unlock => {
                self.book.reveal(.supers);
                self.book.offer(.supers);
            },
            .prestige_unlock => {
                self.book.reveal(.jelly);
                self.book.offer(.jelly);
            },
            else => self.book.offer(.research),
        }
    }

    fn autosaveProgress(self: *@This()) !void {
        if (!self.canSave) return;
        // A failed older write must not cost this one its turn.
        self.saveQueue.finish(self.allocator, self.io) catch |err| std.debug.print("Earlier autosave failed: {}\n", .{err});
        const data = try self.captureProgress();
        try self.saveQueue.submit(self.allocator, self.io, self.savePath, data);
    }

    fn saveProgress(self: *@This()) !void {
        if (!self.canSave) return;
        // An explicit save supersedes any older background snapshot, even if
        // that older write failed. Always attempt the latest state.
        self.saveQueue.finish(self.allocator, self.io) catch |err| std.debug.print("Earlier autosave failed: {}\n", .{err});
        var data = try self.captureProgress();
        defer data.deinit(self.allocator);
        try save.write(self.io, self.savePath, &data);
    }

    fn captureProgress(self: *@This()) !save.Data {
        var data = save.Data{
            .calendar = self.calendar,
            .saved_at = almanac.now(self.io),
            .language = @intFromEnum(locale.current()),
            .ui_scale = ui_scale.user(),
            .window_mode = @intFromEnum(settings.windowMode),
            .music_volume = self.audio.musicVolume,
            .fx_volume = self.audio.fxVolume,
            .cursor_snap = settings.cursorSnap,
            .flower_cards = @intFromEnum(settings.flowerCards),
            .style = @intFromEnum(theme.style),
            .frame_rate = @intFromEnum(settings.frameRate),
            .light_effects = settings.lightEffects,
            .offer_tour = settings.offerTour,
            .tour_step = @intFromEnum(self.lesson.step),
            .guests = self.guests.visits,
            .compact_hud = self.compactHud,
            .field_notes = self.book.known,
            .hints_seen = self.book.seen,
            .honey = self.resources.honey,
            .honey_capacity = self.resources.honeyCapacity,
            .storage_level = self.resources.storageLevel,
            .honey_per_sec = self.resources.honeyPerSec,
            .growth_cooldown = self.resources.growthBoostCooldown,
            .growth_max_cooldown = self.resources.growthBoostMaxCooldown,
            .growth_level = self.resources.growthBoostLevel,
            .beehive_factor = self.getBeehiveHoneyFactor(),
            .beehive_upgrade_cost = 20, // legacy field, popup upgrade removed
            .grid_width = self.gridWidth,
            .grid_height = self.gridHeight,
            .royal_jelly = self.prestige.royalJelly,
            .this_run_honey = self.prestige.thisRunHoney,
            .prestige_unlocked = self.prestige.hasUnlockedPrestige,
            .jelly_spent = self.prestige.jellySpent,
            .aura_multiplier = self.labs.auraMul,
            .stats = self.stats,
            .achievements = self.achievementTracker.unlocked,
        };
        errdefer data.deinit(self.allocator);
        data.queen = self.prestige.queen;
        data.draw_seed = self.prestige.drawSeed;
        for (self.prestige.shopLevels, 0..) |lvl, i| data.shop_levels[i] = lvl;

        var upgrade_it = self.upgradeTree.levels.iterator();
        while (upgrade_it.next()) |entry| {
            const id = entry.key_ptr.*;
            if (id < data.purchased.len and entry.value_ptr.* > 0) {
                data.purchased[id] = true;
                data.levels[id] = entry.value_ptr.*;
            }
        }

        // The count lines carry the whole colony (dormant bees included);
        // the simulated bees are aggregated per grid cell so the save stays
        // bounded by occupied tiles. Grid coords are pan/zoom/window invariant.
        for (self.world.bees.population, 0..) |n, i| data.bee_counts[i] = n;

        const CellKey = struct { bee_type: u8, x: i32, y: i32 };
        var cells = std.AutoHashMap(CellKey, u32).init(self.allocator);
        defer cells.deinit();

        const margin: f32 = @floatFromInt(BEE_CELL_MARGIN);
        const maxCoord: f32 = @as(f32, @floatFromInt(self.gridWidth)) + margin;
        const beeSlice = self.world.bees.list.slice();
        for (beeSlice.items(.pos), beeSlice.items(.ai)) |pos, ai| {
            const index: usize = @intFromEnum(ai.beeType);
            const gridPos = utils.worldToGrid(pos.toVector2(), self.grid.offset, self.grid.scale);
            // Strays that wandered far off the meadow fold back to its rim.
            const key = CellKey{
                .bee_type = @intCast(index),
                .x = @intFromFloat(@floor(finiteInRange(gridPos.x, -margin, maxCoord, 0))),
                .y = @intFromFloat(@floor(finiteInRange(gridPos.y, -margin, maxCoord, 0))),
            };
            const gop = try cells.getOrPut(key);
            if (!gop.found_existing) gop.value_ptr.* = 0;
            gop.value_ptr.* += 1;
        }
        var cell_it = cells.iterator();
        while (cell_it.next()) |entry| {
            try data.bee_cells.append(self.allocator, .{
                .bee_type = entry.key_ptr.bee_type,
                .x = entry.key_ptr.x,
                .y = entry.key_ptr.y,
                .count = entry.value_ptr.*,
            });
        }

        var flower_it = self.world.iterateFlowers();
        while (flower_it.next()) |entity| {
            const grid_pos = self.world.getGridPosition(entity) orelse continue;
            const growth = self.world.getFlowerGrowth(entity) orelse continue;
            const lifespan = self.world.getLifespan(entity) orelse continue;
            if (data.flowers.items.len >= save.MAX_FLOWERS) break;
            try data.flowers.append(self.allocator, .{
                .flower_type = @intFromEnum(growth.flowerType),
                .x = @intFromFloat(grid_pos.x),
                .y = @intFromFloat(grid_pos.y),
                .state = growth.state,
                .growth_time_alive = growth.timeAlive,
                .growth_rate = growth.growthRate,
                .growth_threshold = growth.growthThreshold,
                .has_pollen = growth.hasPollen,
                .pollen_cooldown = growth.pollenCooldown,
                .pollen_multiplier = growth.pollenMultiplier,
                .lifespan_time_alive = lifespan.timeAlive,
                .lifespan_total_time_alive = lifespan.totalTimeAlive,
                .lifespan_time_span = lifespan.timeSpan,
                .is_super = growth.isSuper,
                .is_rotten = growth.isRotten,
            });
        }

        for (0..self.gridHeight) |y| {
            for (0..self.gridWidth) |x| {
                if (meadow_plan.get(@intCast(x), @intCast(y))) |flower| {
                    try data.plans.append(self.allocator, .{ .x = @intCast(x), .y = @intCast(y), .flower_type = @intFromEnum(flower) });
                }
            }
        }
        data.species = patterns.mask();
        data.recipe_hints = patterns.hints;
        return data;
    }

    fn loadProgress(self: *@This()) !void {
        var data = try save.read(self.allocator, self.io, self.savePath);
        defer data.deinit(self.allocator);

        if (data.grid_width < INITIAL_GRID_WIDTH or data.grid_height < INITIAL_GRID_HEIGHT or
            data.grid_width != data.grid_height or data.grid_width > grid_mod.MAX_WIDTH or data.grid_width % 2 == 0)
        {
            return error.InvalidSave;
        }

        var total_bees: u64 = 0;
        for (data.bee_counts) |count| total_bees += count;
        if (total_bees > save.MAX_BEES) return error.SaveTooLarge;

        locale.set(switch (data.language) {
            1 => .portuguese_br,
            else => .english,
        });
        ui_scale.setUser(finiteInRange(data.ui_scale, 0.6, 2.5, 1.0));
        settings.windowMode = settings.WindowMode.fromInt(data.window_mode);
        self.audio.setMusicVolume(finiteInRange(data.music_volume, 0, 1, 0.7));
        self.audio.setFxVolume(finiteInRange(data.fx_volume, 0, 1, 0.7));
        settings.cursorSnap = data.cursor_snap;
        self.compactHud = data.compact_hud;
        theme.setStyle(std.enums.fromInt(theme.Style, data.style) orelse .moonlight);
        settings.frameRate = std.enums.fromInt(settings.FrameRate, data.frame_rate) orelse .display;
        settings.lightEffects = data.light_effects;
        settings.offerTour = data.offer_tour;
        self.lesson.restore(data.tour_step);
        self.guests = .{ .visits = data.guests };
        patterns.restore(data.species, data.recipe_hints);
        self.book.known = data.field_notes;
        self.book.seen = data.hints_seen;
        settings.flowerCards = std.enums.fromInt(settings.FlowerCards, data.flower_cards) orelse .all;

        self.world.deinit();
        self.world = World.init(self.allocator);
        bee_ai_system.resetCaches();
        render_system.resetCaches();

        self.gridWidth = data.grid_width;
        self.gridHeight = data.grid_height;
        self.grid.width = data.grid_width;
        self.grid.height = data.grid_height;
        self.grid.fitToViewport();
        meadow_plan.reset();
        adjacency.invalidate();
        meadow_plan.width = self.gridWidth;
        meadow_plan.height = self.gridHeight;
        for (data.plans.items) |cell| {
            if (cell.x < 0 or cell.y < 0 or cell.x >= self.gridWidth or cell.y >= self.gridHeight or cell.flower_type >= components.FlowerType.count) continue;
            if (cell.x == (self.gridWidth - 1) / 2 and cell.y == (self.gridHeight - 1) / 2) continue;
            meadow_plan.set(cell.x, cell.y, @enumFromInt(cell.flower_type));
        }

        const hive = try spawners.spawnBeehive(&self.world, &self.textures, self.gridWidth, self.gridHeight);
        if (self.world.getBeehive(hive)) |beehive| {
            beehive.honeyConversionFactor = finiteAtLeast(data.beehive_factor, 1.0, 1.0);
        }

        for (data.flowers.items) |flower| {
            if (flower.x < 0 or flower.y < 0 or
                flower.x >= @as(i32, @intCast(self.gridWidth)) or flower.y >= @as(i32, @intCast(self.gridHeight))) continue;
            if (flower.flower_type >= components.FlowerType.count) continue;
            const flower_type: components.FlowerType = @enumFromInt(flower.flower_type);
            const entity = try spawners.spawnFlower(&self.world, &self.textures, spawners.flowerTypeToFlowers(flower_type), flower.x, flower.y);
            if (self.world.getFlowerGrowth(entity)) |growth| {
                growth.state = finiteInRange(flower.state, 0, 4, 0);
                growth.timeAlive = finiteAtLeast(flower.growth_time_alive, 0, 0);
                growth.growthRate = finiteAtLeast(flower.growth_rate, 0.01, 1);
                growth.growthThreshold = finiteAtLeast(flower.growth_threshold, 0.01, 35);
                growth.hasPollen = flower.has_pollen;
                growth.pollenCooldown = finiteAtLeast(flower.pollen_cooldown, 0, 0);
                growth.pollenMultiplier = finiteAtLeast(flower.pollen_multiplier, 0.1, 1);
            }
            if (self.world.getLifespan(entity)) |lifespan| {
                lifespan.timeAlive = finiteAtLeast(flower.lifespan_time_alive, 0, 0);
                lifespan.totalTimeAlive = finiteAtLeast(flower.lifespan_total_time_alive, 0, 0);
                lifespan.timeSpan = finiteAtLeast(flower.lifespan_time_span, 1, 60);
            }
            // A saved SUPER flower is only its anchor entity; restore its
            // double-size form and 2x2 block ownership (if it still fits).
            if (flower.is_super and
                flower.x + 1 < @as(i32, @intCast(self.gridWidth)) and
                flower.y + 1 < @as(i32, @intCast(self.gridHeight)))
            {
                spawners.applySuperForm(&self.world, entity, flower.x, flower.y);
            }
            if (flower.is_rotten) {
                if (self.world.getFlowerGrowth(entity)) |growth| {
                    if (self.world.getLifespan(entity)) |lifespan| {
                        lifespan_system.rotFlower(&self.world, entity, growth, lifespan);
                    }
                }
            }
        }

        // Colony size per type comes from the count lines (which include
        // dormant bees); saves from before the cohort split only summed
        // their cell lines, so those are the fallback.
        var cellSums: [bees_mod.TYPE_COUNT]u64 = @splat(0);
        for (data.bee_cells.items) |cell| {
            if (cell.bee_type < bees_mod.TYPE_COUNT) cellSums[cell.bee_type] += cell.count;
        }

        // Simulated bees keep their saved spatial distribution: each cell's
        // bees are scattered within their tile instead of respawning the
        // whole swarm in a random pile. (Old saves have no cells; their
        // bees are placed by the rebalance below.)
        spawners.syncMeadow(&self.world, &self.grid);
        outer: for (data.bee_cells.items) |cell| {
            const bee_type: components.BeeType = switch (cell.bee_type) {
                0 => .worker,
                1 => .swift,
                2 => .efficient,
                3 => .gardener,
                else => continue,
            };
            const maxCoord = @as(i32, @intCast(self.gridWidth)) + BEE_CELL_MARGIN;
            const cellX: f32 = @floatFromInt(std.math.clamp(cell.x, -BEE_CELL_MARGIN, maxCoord));
            const cellY: f32 = @floatFromInt(std.math.clamp(cell.y, -BEE_CELL_MARGIN, maxCoord));
            for (0..cell.count) |_| {
                if (self.world.bees.list.len >= bees_mod.SIM_CAP) break :outer;
                const gx = cellX + @as(f32, @floatFromInt(rl.getRandomValue(0, 99))) / 100.0;
                const gy = cellY + @as(f32, @floatFromInt(rl.getRandomValue(0, 99))) / 100.0;
                const screenPos = utils.isoToXY(gx, gy, self.grid.tileWidth, self.grid.tileHeight, self.grid.offset.x, self.grid.offset.y, self.grid.scale);
                _ = try self.world.bees.spawnSimulated(bee_type, screenPos);
            }
        }
        for (0..bees_mod.TYPE_COUNT) |t| {
            const n: u64 = @max(@as(u64, data.bee_counts[t]), cellSums[t]);
            self.world.bees.setPopulation(@enumFromInt(t), @intCast(@min(n, bees_mod.MAX_PER_TYPE)));
        }
        try self.world.rebalanceBees();
        self.staggerBeeSearches();

        // A run past the f32 economy saves honey and capacity as "inf"
        // (#64). That's a legitimate, if absurd, late state rather than
        // corruption, so it loads back as inf; only NaN falls back.
        self.resources.honeyCapacity = numberAtLeast(data.honey_capacity, 1, 500);
        self.resources.honey = @min(numberAtLeast(data.honey, 0, 100), self.resources.honeyCapacity);
        self.resources.storageLevel = @max(1, data.storage_level);
        self.resources.honeyPerSec = finiteAtLeast(data.honey_per_sec, 0, 0);
        self.resources.honeyThisSecond = 0;
        self.resources.rateWindowTimer = 0;
        self.resources.growthBoostCooldown = finiteAtLeast(data.growth_cooldown, 0, 0);
        self.resources.growthBoostMaxCooldown = finiteAtLeast(data.growth_max_cooldown, 2, 10);
        self.resources.growthBoostLevel = @max(1, data.growth_level);

        self.upgradeTree.deinit();
        self.upgradeTree = upgrade_tree.State.init(self.allocator);
        for (data.purchased, 0..) |purchased, id| {
            if (!purchased) continue;
            const node = upgrade_tree.findNode(@intCast(id)) orelse continue;
            // Legacy ids are folded into their target's level below.
            var is_legacy = false;
            for (upgrade_tree.LEGACY_LEVEL_MAP) |m| {
                if (m.legacy == id) is_legacy = true;
            }
            if (is_legacy) continue;
            // Old saves only have the "upgrade" flag -> level 1. Repeatables
            // keep whatever level they earned, even above today's cap: a
            // pre-cap run reads as maxed until its ascensions catch up.
            const lvl: u16 = if (node.repeat != null) @max(1, data.levels[id]) else 1;
            try self.upgradeTree.setLevel(@intCast(id), lvl);
        }
        // Old saves: "Grid +2 ring" etc. become extra levels on the single node.
        for (upgrade_tree.LEGACY_LEVEL_MAP) |m| {
            if (m.legacy < data.purchased.len and data.purchased[m.legacy] and self.upgradeTree.isPurchased(m.target)) {
                try self.upgradeTree.setLevel(m.target, self.upgradeTree.level(m.target) + 1);
            }
        }

        // Before 0.3.0 the Prestige node only had to be bought once: every
        // ascend wiped it from the tree and the sticky flag kept Ascend
        // enabled. Now the node must be owned in the current run, so a run
        // carried over from an older build would be locked out of the ascend
        // it was working toward. Grant it for that run only; later runs buy
        // it like everyone else.
        if (data.pre_royal_shop and data.prestige_unlocked and !self.upgradeTree.hasEffect(.prestige_unlock)) {
            try self.upgradeTree.setLevel(upgrade_tree.PRESTIGE_ID, 1);
        }

        self.prestige.royalJelly = data.royal_jelly;
        // An f32-era save that overflowed wrote "inf" for the run total,
        // which read as gain 0 and locked ascending. Credit such a run with
        // the f32 ceiling it provably passed so the player can finally ascend.
        self.prestige.thisRunHoney = if (std.math.isFinite(data.this_run_honey))
            @max(0, data.this_run_honey)
        else
            std.math.floatMax(f32);
        self.prestige.hasUnlockedPrestige = data.prestige_unlocked or self.upgradeTree.hasEffect(.prestige_unlock);
        self.prestige.jellySpent = data.jelly_spent;
        self.prestige.queen = data.queen;
        if (data.draw_seed) |seed| self.prestige.drawSeed = seed;
        for (&self.prestige.shopLevels, 0..) |*lvl, i| lvl.* = data.shop_levels[i];
        self.prestige.sanitize();
        self.stats = data.stats;
        self.calendar = data.calendar;
        if (data.saved_at > 0) {
            self.calendar.away = @max(0, almanac.now(self.io) - data.saved_at);
            if (std.math.isFinite(self.resources.honey)) {
                self.calendar.earned = self.resources.addBonus(almanac.offlineReward(self.resources.honeyPerSec, self.calendar.away, self.world.bees.total() > 0));
                self.prestige.trackHoney(self.calendar.earned);
                self.stats.lifetimeHoney += self.calendar.earned;
            }
        }
        self.achievementTracker.unlocked = data.achievements;
        self.lastSpendCount = self.resources.spendCount;
        self.hiveClickStreak = 0;
        self.fullStorageSeconds = 0;
        spawners.beeCostMul = self.prestige.costMul();
        spawners.superFlowersUnlocked = self.upgradeTree.hasEffect(.super_flower_unlock);
        if (self.prestige.hasUnlockedPrestige or self.stats.prestigeCount > 0) self.book.reveal(.jelly);
        if (spawners.superFlowersUnlocked or self.stats.superFlowersMerged > 0) self.book.reveal(.supers);
        if (self.calendar.reputation > 0) self.book.reveal(.visitors);
        for (self.calendar.archive) |event| {
            if (event == .merchant or event == .queen) self.book.reveal(.visitors);
        }
        bee_ai_system.gardenerPlantChance = bee_ai_system.gardenerChanceForLevel(self.upgradeTree.level(upgrade_tree.GREEN_THUMB_ID));
        bee_ai_system.gardenerCompost = self.upgradeTree.hasEffect(.gardener_compost);
        bee_ai_system.gardenerSweep = self.upgradeTree.hasEffect(.gardener_compost);
        bee_ai_system.gardenerSow = self.upgradeTree.hasEffect(.gardener_sow);
        bee_ai_system.nightPenaltyScale = bee_ai_system.nightPenaltyScaleForLevel(self.upgradeTree.level(upgrade_tree.NIGHT_SHIFT_ID));
        bee_ai_system.beeSpeedMul = bee_ai_system.beeSpeedMulForLevel(self.upgradeTree.level(upgrade_tree.TAILWIND_ID));
        bee_ai_system.bagCapacity = bee_ai_system.bagCapacityForLevel(self.upgradeTree.level(upgrade_tree.SADDLEBAGS_ID));
        for (upgrade_tree.TRAINING_IDS, 0..) |id, t| bee_ai_system.trainingLevel[t] = self.upgradeTree.level(id);
        flower_growth_system.growthMul = flower_growth_system.growthMulForLevel(self.upgradeTree.level(upgrade_tree.FERTILE_SOIL_ID));
        spawners.beeLifespanMul = spawners.beeLifespanMulForLevel(self.upgradeTree.level(upgrade_tree.BEE_VITALITY_ID));
        lifespan_system.rotChancePercent = lifespan_system.rotChanceForLevel(self.upgradeTree.level(upgrade_tree.HARDY_BLOOMS_ID));
        ui.action_hud.setBulkTier(self.upgradeTree.level(upgrade_tree.BULK_ORDER_ID));
        ui.action_hud.setShopTier(self.prestige.shopLevel(.wholesale_contract));
        bee_ai_system.milestonesUnlocked = self.prestige.shopLevel(.queens_count) > 0;
        // The bees above were respawned with base lifespans before the tree
        // was applied; stretch them to the boosted span now.
        if (spawners.beeLifespanMul != 1.0) self.multiplyBeeLifespans(spawners.beeLifespanMul);
        // Derived from the tree levels (the saved multiplier is legacy).
        self.labs.auraMul = labs.auraMultiplierForLevel(self.upgradeTree.level(upgrade_tree.AURA_ID));
        self.labs.auraReach = if (self.upgradeTree.isPurchased(upgrade_tree.AURA_ID))
            labs.auraReachForLevel(self.upgradeTree.level(upgrade_tree.AURA_REACH_ID))
        else
            0;

        self.cachedBeeCount = @intCast(self.world.bees.total());
        self.cachedFlowerCount = self.world.entityToFlowerGrowth.count();
        self.recountBeeTypes();
        self.cachedHoneyFactor = self.getBeehiveHoneyFactor();
        self.floatingTexts.items.clearRetainingCapacity();
        self.autosaveTimer = 0;
    }

    /// Randomize the restored bees' first flower search. Loaded bees all
    /// start with no target; at large populations, the whole swarm scanning
    /// the flower cache on the same frames is a visible post-load hitch.
    fn staggerBeeSearches(self: *@This()) void {
        for (self.world.bees.list.items(.ai)) |*ai| {
            ai.searchCooldown = @as(f32, @floatFromInt(rl.getRandomValue(0, 100))) / 100.0;
        }
    }

    fn beeTypeOf(action: actions.BuyAction) components.BeeType {
        return switch (action) {
            .buy_worker_bee => .worker,
            .buy_swift_bee => .swift,
            .buy_efficient_bee => .efficient,
            .buy_gardener_bee => .gardener,
        };
    }

    /// Queen's Count: the milestone multiplier the bought type has right now.
    fn milestoneMulFor(self: *const @This(), action: actions.BuyAction) f32 {
        if (!bee_ai_system.milestonesUnlocked) return 1;
        return bee_ai_system.milestoneMul(self.world.bees.count(beeTypeOf(action)));
    }

    /// Fire the milestone juice once per purchase that crossed one or more
    /// thresholds (a bulk buy may skip several; that's one burst, not one
    /// per bee).
    fn celebrateMilestone(self: *@This(), action: actions.BuyAction, before: f32) void {
        if (self.milestoneMulFor(action) <= before) return;
        ui.action_hud.flashMilestone(@intFromEnum(beeTypeOf(action)));
        self.audio.playShopBuy();
    }

    /// Honey for clearing one rotten flower by hand: half a second of the
    /// run's current income so it scales with the game but stays a treat
    /// (3 s felt like real income late game), with a floor so the very
    /// first clears still show a number.
    pub const ROT_CLEAR_REWARD_SECONDS: f32 = 0.5;
    pub const ROT_CLEAR_REWARD_MIN: f32 = 5;

    pub fn rotClearReward(honeyPerSec: f32) f32 {
        if (!std.math.isFinite(honeyPerSec)) return ROT_CLEAR_REWARD_MIN;
        return @max(ROT_CLEAR_REWARD_MIN, honeyPerSec * ROT_CLEAR_REWARD_SECONDS);
    }

    fn finiteAtLeast(value: f32, minimum: f32, fallback: f32) f32 {
        if (!std.math.isFinite(value)) return fallback;
        return @max(minimum, value);
    }

    /// finiteAtLeast that keeps an infinite value: honey past the f32
    /// economy is a real game state (#64), only NaN means a broken file.
    fn numberAtLeast(value: f32, minimum: f32, fallback: f32) f32 {
        if (std.math.isNan(value)) return fallback;
        return @max(minimum, value);
    }

    fn finiteInRange(value: f32, minimum: f32, maximum: f32, fallback: f32) f32 {
        if (!std.math.isFinite(value)) return fallback;
        return std.math.clamp(value, minimum, maximum);
    }
};
