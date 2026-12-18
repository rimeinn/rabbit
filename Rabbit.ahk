/*
 * Copyright (c) 2023 - 2026 Xuesong Peng <pengxuesong.cn@gmail.com>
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
#Requires AutoHotkey v2.0
#SingleInstance Ignore
#NoTrayIcon

#Include <RabbitApplication>
#Include <RabbitCommon>
#Include <RabbitCommandLine>
#Include <RabbitDeployerApplication>
#Include <RabbitDeployerWorkerApplication>
#Include <RabbitRimeBootstrap>
#Include <RabbitCompiledResourcePolicy>
/*@Ahk2Exe-Keep
#Include Lib\RabbitCompiledResources.ahk
*/

; Ahk2Exe processes shared includes again when it embeds the settings script.
; Keep executable metadata and icons in the main entry point to avoid duplicates.
;@Ahk2Exe-SetInternalName rabbit
;@Ahk2Exe-SetProductName 玉兔毫
;@Ahk2Exe-SetOrigFilename Rabbit.ahk
;@Ahk2Exe-SetCompanyName rimeinn
;@Ahk2Exe-SetCopyright Copyright (c) 2023 - 2026 Xuesong Peng
;@Ahk2Exe-SetDescription 由 AutoHotkey 实现的 Rime 输入法
;@Ahk2Exe-SetVersion %U_version%
;@Ahk2Exe-SetLanguage 0x0804
; Keep the three tray icons consecutive. AutoHotkey's group 206 reuses
; frame IDs 9-11, which rcedit assigns to the largest main icon sizes.
;@Ahk2Exe-SetMainIcon Lib\rabbit.ico
;@Ahk2Exe-AddResource Lib\rabbit-ascii.ico, 160
;@Ahk2Exe-AddResource Lib\rabbit-alt.ico,   161
;@Ahk2Exe-AddResource RabbitSettings.ahk, SETTINGS

global rabbit_entry_options := RabbitEntryOptions.Parse(A_Args)
if !rabbit_entry_options.is_worker {
    A_IconHidden := false
}
RabbitCompiledResourcePolicy.ExtractIfCompiled()
global rabbit_rime_path := RabbitRimeBootstrap.Prepare()
global rabbit_application := rabbit_entry_options.is_worker
    ? RabbitDeployerWorkerApplication(RimeApi(rabbit_rime_path))
    : (rabbit_entry_options.is_deployer
        ? RabbitDeployerApplication(RimeApi(rabbit_rime_path))
        : RabbitApplication(RimeApi(rabbit_rime_path)))
if rabbit_entry_options.is_deployer {
    ExitApp(rabbit_application.Run(rabbit_entry_options.application_args))
} else {
    rabbit_application.Run(rabbit_entry_options.application_args)
}
