# 前端配置参考

发布包中的默认配置文件位于程序目录的 `Data/rabbit.yaml`。下表列出方案开发和用户定制最常用的字段；没有列出的字段仍可能在设置窗口中可用。仓库贡献者查看默认配置的源文件时，对应路径是 `schemas/rabbit.yaml`。

## 根级设置

| 路径 | 默认值 | 说明 |
| --- | --- | --- |
| `language` | `auto` | 界面语言；需要重新部署 |
| `show_tips` | `true` | 是否显示输入状态提示 |
| `show_tips_time` | `1200` | 状态提示时长，单位为毫秒 |
| `suspend_hotkey` | `null` | 启用／禁用快捷键，例如 `Control+Shift+F12` 或 `Alt+a`。设为 `null` 解除绑定 |
| `global_ascii` | `false` | 是否在程序之间共享中西文状态 |
| `fix_candidate_box` | `false` | 组字时保持候选窗位置 |
| `bypass_password_fields` | `true` | 密码输入框绕过 Rime |
| `send_by_clipboard_length` | `8` | 长度达到阈值时通过剪贴板上屏 |

`send_by_clipboard_length` 设为 `0` 时始终使用剪贴板，负数表示从不使用，正整数表示单次提交的文字长度达到该值时使用。

## 应用适配

`app_options` 按进程文件名匹配应用，忽略大小写。手写配置时建议统一使用小写。每个程序可独立设置以下两项。

| 路径 | 说明 |
| --- | --- |
| `app_options/<程序名>/ascii_mode` | `true` 预设英文，`false` 预设中文。启用 `global_ascii` 后忽略此项 |
| `app_options/<程序名>/send_by_clipboard_length` | 取值与根级同名字段相同。未指定时跟随全局阈值，不受 `global_ascii` 影响 |

例如，在 `rabbit.custom.yaml` 的 `patch` 中加入下面一项并重新部署，微信就会始终使用剪贴板上屏。
这项设置保留微信原有的输入状态规则，也不影响其他程序。

```yaml
patch:
  "app_options/weixin.exe/send_by_clipboard_length": 0
```

MyGo 编辑框和需要逐字输入以定位项目的列表等控件仍优先直接上屏，忽略应用和全局剪贴板阈值。

## 外观设置

| 路径 | 默认值 | 说明 |
| --- | --- | --- |
| `style/color_scheme` | `aqua` | 浅色模式配色方案标识 |
| `style/color_scheme_dark` | `null` | 深色模式配色；为空时跟随浅色配色 |
| `style/preedit_type` | `composition` | 预编辑显示编码或高亮候选 |
| `style/floating_preedit` | `false` | 是否显示浮动预编辑框 |
| `style/font_face` | `Microsoft YaHei UI` | 候选文字字体及回退字体 |
| `style/font_point` | `14` | 候选文字字号 |
| `style/layout/type` | `stacked` | `stacked`（纵向堆叠）、`flow`（横向流式）或 `vertical_text`（竖排文字） |
| `style/layout/flow_rows` | `5` | 横向流式的展开页数 |
| `style/layout/min_width` | `160` | 纵向堆叠最小宽度 |
| `style/layout/min_height` | `160` | 竖排文字最小高度 |

## 阴影设置

| 路径 | 范围 | 说明 |
| --- | --- | --- |
| `style/layout/shadow_radius` | `0–64` | 阴影半径，零表示关闭 |
| `style/layout/shadow_offset_x` | `-128–128` | 水平偏移，正值向右 |
| `style/layout/shadow_offset_y` | `-128–128` | 垂直偏移，正值向下 |

阴影颜色位于配色方案中：`shadow_color`、`hilited_shadow_color`、`hilited_candidate_shadow_color` 和 `candidate_shadow_color`。半径非零且颜色不透明度非零时才会显示。
