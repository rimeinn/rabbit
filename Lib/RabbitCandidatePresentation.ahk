/*
 * Copyright (c) 2023 - 2027 Xuesong Peng <pengxuesong.cn@gmail.com>
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <http://www.gnu.org/licenses/>.
 *
 */

class RabbitCandidatePresentation {
    __New(context, label_format, preedit_type := "composition", page?) {
        local before_selection, selected, after_selection, cursor
        page := page ?? RabbitCandidatePage(context)
        local menu := page.menu
        local candidates := menu.candidates
        RabbitGetPreeditText(
            context, preedit_type, &before_selection, &selected, &after_selection, &cursor)
        this.preedit := {
            before_selection: before_selection,
            selected: selected,
            after_selection: after_selection,
            cursor: cursor
        }
        this.highlighted_index := menu.highlighted_candidate_index + 1
        this.candidates := []

        loop menu.num_candidates {
            local label := page.GetLabel(A_Index)
            this.candidates.Push({
                label: Format(label_format, label),
                text: candidates[A_Index].text,
                comment: candidates[A_Index].comment,
                highlighted: A_Index == this.highlighted_index
            })
        }
    }

    ; Highlight changes affect paint, but not the measured layout. Compare
    ; the data once so an unchanged frame still needs only one scan.
    HasSameContent(other, &same_layout := false) {
        same_layout := false
        if !(other is RabbitCandidatePresentation) {
            return false
        }
        local preedit := this.preedit
        local other_preedit := other.preedit
        if preedit.before_selection !== other_preedit.before_selection
            || preedit.selected !== other_preedit.selected
            || preedit.after_selection !== other_preedit.after_selection
            || this.candidates.Length != other.candidates.Length {
            return false
        }
        local cursor := preedit.cursor
        local other_cursor := other_preedit.cursor
        if !!cursor != !!other_cursor
            || (cursor && (cursor.text !== other_cursor.text
                || cursor.segment !== other_cursor.segment
                || cursor.offset !== other_cursor.offset)) {
            return false
        }
        local has_flow_page_size := HasProp(this, "flow_page_size")
        if has_flow_page_size != HasProp(other, "flow_page_size")
            || (has_flow_page_size && this.flow_page_size !== other.flow_page_size) {
            return false
        }
        local same_highlight := this.highlighted_index == other.highlighted_index
        local index, candidate
        for index, candidate in this.candidates {
            local other_candidate := other.candidates[index]
            if candidate.label !== other_candidate.label
                || candidate.text !== other_candidate.text
                || candidate.comment !== other_candidate.comment {
                return false
            }
            if candidate.highlighted !== other_candidate.highlighted {
                same_highlight := false
            }
            local preview := HasProp(candidate, "preview") ? candidate.preview : false
            local other_preview := HasProp(other_candidate, "preview") ? other_candidate.preview : false
            if preview !== other_preview {
                return false
            }
        }
        same_layout := true
        return same_highlight
    }
}

class RabbitCandidatePage {
    ; The copied menu still holds pointers owned by the current Rime context.
    __New(context) {
        this.context := context
        this.menu := context.menu
        this.labels_loaded := false
    }

    GetLabel(index) {
        ; A preedit-only presentation has no labels to read.
        if !this.labels_loaded {
            this.has_custom_labels := !!this.context.select_labels[0]
            this.select_keys := this.menu.select_keys
            this.select_key_count := StrLen(this.select_keys)
            this.page_size := this.menu.page_size
            this.labels_loaded := true
        }
        local label := String(index)
        if index <= this.page_size && this.has_custom_labels {
            local custom_label := this.context.select_labels[index]
            return custom_label == "" ? label : custom_label
        }
        if index <= this.select_key_count {
            return SubStr(this.select_keys, index, 1)
        }
        return label
    }
}

RabbitGetPreeditText(context, preedit_type, &pre_selected, &selected, &post_selected, &cursor) {
    local preview
    if preedit_type = "preview"
        && HasProp(context, "commit_text_preview")
        && (preview := context.commit_text_preview) {
        pre_selected := ""
        selected := preview
        post_selected := ""
        cursor := {text: "‸", segment: "after_selection", offset: 0}
        return true
    }
    return RabbitGetCompositionText(
        context.composition, &pre_selected, &selected, &post_selected, &cursor)
}

RabbitGetCompositionText(composition, &pre_selected, &selected, &post_selected, &cursor) {
    local preedit
    pre_selected := ""
    selected := ""
    post_selected := ""
    cursor := 0
    if !(preedit := composition.preedit) {
        return false
    }
    static cursor_text := "‸" ; Alternative cursor: 𝙸

    local preedit_length := StrPut(preedit, "UTF-8")
    local selected_start := composition.sel_start
    local selected_end := composition.sel_end

    local cursor_pos := composition.cursor_pos
    if 0 <= cursor_pos && cursor_pos <= preedit_length {
        cursor := {text: cursor_text}
        if 0 <= selected_start && selected_start < selected_end && selected_end <= preedit_length {
            if cursor_pos <= selected_start {
                cursor.segment := "before_selection"
                cursor.offset := cursor_pos
            } else if cursor_pos < selected_end {
                cursor.segment := "selected"
                cursor.offset := cursor_pos - selected_start
            } else {
                cursor.segment := "after_selection"
                cursor.offset := cursor_pos - selected_end
            }
        } else {
            cursor.segment := "before_selection"
            cursor.offset := cursor_pos
        }
    }

    local preedit_buffer
    {
        preedit_buffer := Buffer(preedit_length, 0)
        StrPut(preedit, preedit_buffer, "UTF-8")
    }

    if 0 <= selected_start && selected_start < selected_end && selected_end <= preedit_length {
        pre_selected := StrGet(preedit_buffer, selected_start, "UTF-8")
        selected := StrGet(preedit_buffer.Ptr + selected_start, selected_end - selected_start, "UTF-8")
        post_selected := StrGet(preedit_buffer.Ptr + selected_end, "UTF-8")
        return true
    } else {
        pre_selected := StrGet(preedit_buffer, "UTF-8")
        return false
    }
}

RabbitGetPreeditGroups(preedit) {
    local groups := []
    local names := ["before_selection", "selected", "after_selection"]
    local index := 0
    local cursor := preedit.cursor

    for name in names {
        index += 1
        local text := preedit.%name%
        local group := {
            name: name,
            highlighted: index == 2,
            segments: []
        }
        if cursor && cursor.segment = name {
            local before_cursor, after_cursor
            RabbitSplitUtf8Text(text, cursor.offset, &before_cursor, &after_cursor)
            if before_cursor {
                group.segments.Push({text: before_cursor, cursor: false})
            }
            group.segments.Push({text: cursor.text, cursor: true})
            if after_cursor {
                group.segments.Push({text: after_cursor, cursor: false})
            }
        } else if text {
            group.segments.Push({text: text, cursor: false})
        }
        groups.Push(group)
    }
    return groups
}

RabbitSplitUtf8Text(text, byte_offset, &before, &after) {
    local buffer_length := StrPut(text, "UTF-8")
    local text_buffer := Buffer(buffer_length, 0)
    StrPut(text, text_buffer, "UTF-8")
    before := byte_offset > 0 ? StrGet(text_buffer, byte_offset, "UTF-8") : ""
    after := StrGet(text_buffer.Ptr + byte_offset, "UTF-8")
}
