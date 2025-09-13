const help_message =
    \\-n, --number   <usize> Number of connections needed to win
    \\-h, --help             Print this help, then exit.
;

const digit_characters = "0123456789";

const escapes = blk: {
    if (builtin.os.tag == .windows) {
        break :blk .{
            .red = "",
            .yellow = "",
            .empty = "",
            .reset = "",
            .clear = "",
        };
    } else {
        break :blk .{
            .red = "\x1b[30;41;1m",
            .yellow = "\x1b[30;103;1m",
            .empty = "\x1b[40;1m",
            .reset = "\x1b[0m",
            .clear = "\x1b[2J",
        };
    }
};

const coins = blk: {
    if (builtin.os.tag == .windows) {
        break :blk .{
            .red = "R",
            .yellow = "Y",
            .empty = "_",
        };
    } else {
        break :blk .{
            .red = "R",
            .yellow = "Y",
            .empty = "E",
        };
    }
};

pub fn checkGrid(grid: [][]State, connections: usize) State {
    // col check
    for (0..grid.len) |x| {
        for (0..grid[0].len - connections + 1) |y| {
            var last_colour = State.EMPTY;
            var consecutive: usize = 0;
            for (0..connections) |inc| {
                const current_point = grid[x][grid[0].len - y - 1 - inc];
                if (current_point == last_colour and last_colour != State.EMPTY) {
                    consecutive += 1;
                } else {
                    last_colour = current_point;
                    consecutive = 1;
                }
            }
            if (consecutive == connections) {
                return last_colour;
            }
        }
    }

    // row check
    for (0..grid[0].len) |y| {
        for (0..grid.len - connections + 1) |x| {
            var last_colour = State.EMPTY;
            var consecutive: usize = 0;
            for (0..connections) |inc| {
                const current_point = grid[x + inc][y];
                if (current_point == last_colour and last_colour != State.EMPTY) {
                    consecutive += 1;
                } else {
                    last_colour = current_point;
                    consecutive = 1;
                }
            }
            if (consecutive == connections) {
                return last_colour;
            }
        }
    }

    // diagonal check
    for (0..grid.len - connections + 1) |x| {
        for (0..grid[0].len - connections + 1) |y| {
            var last_colour = State.EMPTY;
            var consecutive: usize = 0;
            for (0..connections) |inc| {
                const current_point = grid[x + inc][grid[0].len - y - 1 - inc];
                if (current_point == last_colour and last_colour != State.EMPTY) {
                    consecutive += 1;
                } else {
                    last_colour = current_point;
                    consecutive = 1;
                }
            }
            if (consecutive == connections) {
                return last_colour;
            }
        }
    }
    for (0..grid.len - connections + 1) |x| {
        for (0..grid[0].len - connections + 1) |y| {
            var last_colour = State.EMPTY;
            var consecutive: usize = 0;
            for (0..connections) |inc| {
                const current_point = grid[grid.len - x - inc - 1][grid[0].len - y - 1 - inc];
                if (current_point == last_colour and last_colour != State.EMPTY) {
                    consecutive += 1;
                } else {
                    last_colour = current_point;
                    consecutive = 1;
                }
            }
            if (consecutive == connections) {
                return last_colour;
            }
        }
    }

    return State.EMPTY;
}

pub fn printState(grid: [][]State, stdout: *std.Io.Writer) !void {
    for (0..grid.len) |col| {
        try stdout.print("{d: ^3} ", .{col + 1});
    }
    try stdout.print("\n", .{});
    for (0..grid[0].len) |col| {
        for (0..grid.len) |row| {
            if (grid[row][col] == State.RED) {
                try stdout.print(" {s}{s}{s}  ", .{ escapes.red, coins.red, escapes.reset });
            } else if (grid[row][col] == State.YELLOW) {
                try stdout.print(" {s}{s}{s}  ", .{ escapes.yellow, coins.yellow, escapes.reset });
            } else {
                try stdout.print(" {s}{s}{s}  ", .{ escapes.empty, coins.empty, escapes.reset });
            }
        }
        try stdout.flush();
        try stdout.print("\n", .{});
    }
    try stdout.flush();
}

const State = enum {
    EMPTY,
    RED,
    YELLOW,
};

pub fn main() !void {
    var stdout_buf: [1024]u8 = undefined;
    var stdout_writer = std.fs.File.stdout().writer(&stdout_buf);
    const stdout = &stdout_writer.interface;

    var stdin_buf: [1024]u8 = undefined;
    var stdin_reader = std.fs.File.stdin().reader(&stdin_buf);
    const stdin = &stdin_reader.interface;

    var gpa: std.heap.GeneralPurposeAllocator(.{}) = .init;
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    const parameters = comptime clap.parseParamsComptime(help_message);

    var connections: usize = undefined;

    {
        var diagnostic = clap.Diagnostic{};
        var result = clap.parse(clap.Help, &parameters, clap.parsers.default, .{
            .diagnostic = &diagnostic,
            .allocator = allocator,
        }) catch |err| {
            try diagnostic.reportToFile(.stderr(), err);
            return err;
        };
        defer result.deinit();

        if (result.args.help != 0) {
            try stdout.print("{s}\n", .{help_message});
            try stdout.flush();
            return;
        } else {
            if (result.args.number) |number| {
                connections = number;
            } else {
                connections = 4;
            }
        }
    }

    const col_template = try allocator.alloc(State, connections * 2);
    defer allocator.free(col_template);

    const grid = try allocator.alloc([]State, connections * 3);
    defer allocator.free(grid);

    for (0..grid.len) |idx| {
        grid[idx] = try allocator.dupe(State, col_template);
        defer allocator.free(grid[idx]);
    }

    for (0..grid[0].len) |col| {
        for (0..grid.len) |row| {
            grid[row][col] = State.EMPTY;
        }
    }

    // try stdout.print("grid is {} by {}\n", .{ grid.len, grid[0].len });

    var player: State = State.RED;
    try stdout.print("{s}", .{escapes.clear});
    try stdout.flush();

    // main loop
    while (true) {
        var column: usize = undefined;

        while (true) {
            try printState(grid, stdout);
            if (player == State.RED) {
                try stdout.print("{s}RED{s}, pick a column (1-{} inc.) > ", .{ escapes.red, escapes.reset, grid.len });
            } else {
                try stdout.print("{s}YELLOW{s}, pick a column (1-{} inc.) > ", .{ escapes.yellow, escapes.reset, grid.len });
            }
            try stdout.flush();

            // var input_buf: [1024]u8 = undefined;
            // var w: std.io.Writer = .fixed(&input_buf);
            // const input_len = try stdin.streamDelimiterLimit(&w, '\n', .unlimited);

            var input: []u8 = undefined;
            if (builtin.os.tag == .windows) {
                const input_raw = try stdin.takeDelimiterExclusive('\n');
                input = input_raw[0 .. input_raw.len - 1];
            } else {
                input = try stdin.takeDelimiterExclusive('\n');
            }

            // var input: []u8 = undefined;
            // if (input_buf[input_len - 1] == '\r') {
            //     input = input_buf[0 .. input_len - 1];
            // } else {
            //     input = input_buf[0..input_len];
            // }

            // _ = try stdin.takeDelimiterInclusive('\n');

            column = std.fmt.parseInt(usize, input, 10) catch 0;

            try stdout.print("{s}", .{escapes.clear});
            if (column == 0 or column > grid.len) {
                try stdout.print("invalid column number!\n", .{});
                try stdout.flush();
            } else if (grid[column - 1][0] != State.EMPTY) {
                try stdout.print("column {} is full!\n", .{column});
                try stdout.flush();
            } else {
                try stdout.flush();
                break;
            }
        }

        // place
        for (0..grid[column - 1].len) |row| {
            const position = grid[column - 1].len - row - 1;
            if (grid[column - 1][position] == State.EMPTY) {
                grid[column - 1][position] = player;
                break;
            }
        }

        // check
        const winner = checkGrid(grid, connections);

        if (winner != State.EMPTY) {
            try printState(grid, stdout);
        }
        if (winner == State.RED) {
            try stdout.print("{s}RED{s} wins!\n", .{ escapes.red, escapes.reset });
            break;
        } else if (winner == State.YELLOW) {
            try stdout.print("{s}YELLOW{s} wins!\n", .{ escapes.yellow, escapes.reset });
            break;
        }

        if (player == State.RED) {
            player = State.YELLOW;
        } else {
            player = State.RED;
        }
    }
    try stdout.flush();
    _ = try stdin.takeDelimiterInclusive('\n');
}

const std = @import("std");
const clap = @import("clap");
const builtin = @import("builtin");
