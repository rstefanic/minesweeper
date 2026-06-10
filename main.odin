package main

import "core:fmt"
import "core:math/rand"
import "core:strings"
import "core:strconv"

import rl "vendor:raylib"

Mine :: struct {
    sweeped: bool,  // has the user sweeped it?
    dangerous: bool // is this mine active?
}

SCREEN_W :: 220
SCREEN_H :: 240
ROW_SIZE :: 9
COL_SIZE :: 9
MINE_W :: 20
MINE_H :: 20

State :: struct {
    game_over: bool,
    game_won: bool,
    board: [ROW_SIZE * COL_SIZE]Mine,

    // `first_move_made` is used to set the board after
    // the user has made their first selection so that
    // they don't just click a bomb and lose immediately. 
    first_move_made: bool,
}
state := State{}

main :: proc() {
    rl.InitWindow(SCREEN_W, SCREEN_H, "Minesweeper")
    defer rl.CloseWindow()
    rl.SetTargetFPS(60)

    for !rl.WindowShouldClose() {
        // Check if the user has won
        if player_won() {
            state.game_over = true
            state.game_won = true
        }
        
        rl.BeginDrawing()
        rl.ClearBackground(rl.RAYWHITE)

        // "Home" button at top
        home_icon: cstring = "#186#" if state.game_won else "#185#"
        if rl.GuiButton(rl.Rectangle{100, 10, 20, 20}, home_icon) {
            state_reset()
        }

        offset_x :: 20.0
        offset_y :: 40.0
        for y: u32 = 0; y < ROW_SIZE; y += 1 {
            for x: u32 = 0; x < COL_SIZE; x += 1 {
                mine := &state.board[(y * ROW_SIZE) + x]

                start_x := x * MINE_W + offset_x
                start_y := y * MINE_H + offset_y

                // Determine the icon we'll show for this tile.
                icon: cstring = ""
                if state.game_over && mine.dangerous {
                    // Show where the dangerous mines are when the game's over.
                    icon = "#186#" if state.game_won else "#152#"
                } else if state.game_over || mine.sweeped {
                    // Show how many dangerous mines are around this tile.
                    count := count_nearby_mines(x, y)
                    if count > 0 {
                        buf: [2]byte
                        tmp := strconv.write_int(buf[:], i64(count), 10)                        
                        icon = strings.clone_to_cstring(tmp)
                    }
                }

                // Disable the toggle if it's been sweeped of if it's game over.
                if mine.sweeped || state.game_over {
                    rl.GuiDisable()
                }
                defer rl.GuiEnable()

                previously_toggled := mine.sweeped 
                rl.GuiToggle(rl.Rectangle{f32(start_x), f32(start_y), MINE_W, MINE_H}, icon, &mine.sweeped)               

                // Was this toggle selected in this frame?
                if !previously_toggled && mine.sweeped  {
                    // Set the board once the user's made their first move.
                    if !state.first_move_made {
                        state.first_move_made = true
                        safe_index := (y * ROW_SIZE) + x
                       state_set_board(safe_index)
                        mine.sweeped = true
                    }

                    // Sweep nearby mines to help the user.
                    visited := make(map[u32]bool)
                    defer delete(visited)
                    sweep_nearby_zero_counts(x, y, &visited)
                }

                if mine.sweeped {
                    if mine.dangerous {
                        state.game_over = true
                    }
                }
            }            
        }

        rl.EndDrawing()
    }
}

state_reset :: proc() {
    for i := 0; i < ROW_SIZE * COL_SIZE; i += 1 {
        state.board[i].sweeped = false
        state.board[i].dangerous = false
    }    

    state.game_over = false
    state.game_won= false
    state.first_move_made = false
}

state_set_board :: proc(safe_index: u32) {
    for i: u32 = 0; i < ROW_SIZE * COL_SIZE; i += 1 {
        state.board[i].sweeped = false

        dangerous := false if i == safe_index else rand.int32_range(1, 4) == 1
        state.board[i].dangerous = dangerous
    }    
}

board_index_invalid:: proc(index: u32) -> bool {
    return index < 0 || index > (ROW_SIZE * COL_SIZE - 1)
}

is_dangerous :: proc(index: u32) -> bool {
    if board_index_invalid(index) {
        return false
    }

    return state.board[index].dangerous
}

count_nearby_mines :: proc(x: u32, y: u32) -> u32 {
    count: u32 = 0
    target := (y * ROW_SIZE) + x

    is_left_edge:  bool = left_edge_index(target)
    is_right_edge: bool = right_edge_index(target)

    count += 1 if is_dangerous(target - 1) && !is_left_edge             else 0 // left
    count += 1 if is_dangerous(target + 1) && !is_right_edge            else 0 // right
    count += 1 if is_dangerous(target - ROW_SIZE)                       else 0 // top
    count += 1 if is_dangerous(target - ROW_SIZE - 1) && !is_left_edge  else 0 // top left
    count += 1 if is_dangerous(target - ROW_SIZE + 1) && !is_right_edge else 0 // top right
    count += 1 if is_dangerous(target + ROW_SIZE)                       else 0 // bottom
    count += 1 if is_dangerous(target + ROW_SIZE - 1) && !is_left_edge  else 0 // bottom left
    count += 1 if is_dangerous(target + ROW_SIZE + 1) && !is_right_edge else 0 // bottom right

    return count
}

left_edge_index :: proc(index: u32) -> bool {
    return (index % ROW_SIZE) == 0
}

right_edge_index:: proc(index: u32) -> bool {
    return (index % ROW_SIZE) == (ROW_SIZE - 1) // -1 since each row is 0-8
}

sweep_nearby_zero_counts :: proc(x: u32, y: u32, visited: ^map[u32]bool) {
    index := (y * ROW_SIZE) + x
    if board_index_invalid(index) {
        return 
    }

    _, exists := visited[index]
    if exists {
        return
    }

    visited[index] = true
    mine := &state.board[index]
    if mine.dangerous {
        return
    }

    mine.sweeped = true

    if !left_edge_index(index) {
        sweep_nearby_zero_counts(x - 1, y, visited)
    }

    if !right_edge_index(index) {
        sweep_nearby_zero_counts(x + 1, y, visited)
    }

    sweep_nearby_zero_counts(x, y - 1, visited)
    sweep_nearby_zero_counts(x, y + 1, visited)
}

player_won :: proc() -> bool {
    for i: u32 = 0; i < ROW_SIZE * COL_SIZE; i += 1 {
        mine := state.board[i]
        if !mine.dangerous && !mine.sweeped {
            return false
        }
    }

    return true
}
