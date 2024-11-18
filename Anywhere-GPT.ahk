#NoEnv
#SingleInstance Force
#Persistent
SendMode Input
SetWorkingDir %A_ScriptDir%
SetBatchLines, -1
ListLines, Off

global APP_NAME := "Anywhere GPT"
global SETTINGS_PATH := A_ScriptDir . "\settings.ini"
global ACTIVE_PROFILE := "Quick Scan"
global PROFILES := {}

if (A_Args.Length() && A_Args[1] = "--check")
    ExitApp

PROFILES["Quick Scan"] := {endpoint: "https://api.openai.com/v1/chat/completions"
    , model: "gpt-4o-mini", keySection: "OpenAI"}
PROFILES["Full Scan"] := {endpoint: "https://api.openai.com/v1/chat/completions"
    , model: "gpt-4o", keySection: "OpenAI"}

RefreshCustomProfile()
BuildTrayMenu()
return

^[::RunSelectedText()
^+[::RunInstruction()
^]::Reload

ChooseProfile:
SelectProfile(A_ThisMenuItem)
return

ReloadAntiShield:
Reload
return

ExitAntiShield:
ExitApp
return

BuildTrayMenu()
{
    global APP_NAME, ACTIVE_PROFILE

    Menu, ProfileMenu, Add, Quick Scan, ChooseProfile
    Menu, ProfileMenu, Add, Full Scan, ChooseProfile
    Menu, ProfileMenu, Add, Custom, ChooseProfile
    Menu, ProfileMenu, Check, %ACTIVE_PROFILE%

    Menu, Tray, NoStandard
    Menu, Tray, Tip, %APP_NAME%
    Menu, Tray, Add, Model profile, :ProfileMenu
    Menu, Tray, Add
    Menu, Tray, Add, Reload, ReloadAntiShield
    Menu, Tray, Add, Exit, ExitAntiShield
}

SelectProfile(profileName)
{
    global ACTIVE_PROFILE

    Menu, ProfileMenu, Uncheck, Quick Scan
    Menu, ProfileMenu, Uncheck, Full Scan
    Menu, ProfileMenu, Uncheck, Custom
    ACTIVE_PROFILE := profileName
    Menu, ProfileMenu, Check, %ACTIVE_PROFILE%
    TrayTip, Anywhere GPT, Active profile: %ACTIVE_PROFILE%, 2, 1
}

RefreshCustomProfile()
{
    global PROFILES, SETTINGS_PATH

    IniRead, endpoint, %SETTINGS_PATH%, Custom, ENDPOINT, http://localhost:8000/v1/chat/completions
    IniRead, model, %SETTINGS_PATH%, Custom, MODEL, local-model
    PROFILES["Custom"] := {endpoint: endpoint, model: model, keySection: "Custom"}
}

RunSelectedText()
{
    selectedText := CaptureSelection()
    if (selectedText = "")
        return

    systemPrompt := "Respond to the selected text accurately and concisely. Return only the useful response."
    answer := RequestCompletion(systemPrompt, selectedText)
    if (answer != "")
        PasteText(answer)
}

RunInstruction()
{
    selectedText := CaptureSelection()
    if (selectedText = "")
        return

    InputBox, instruction, Anywhere GPT, What should Anywhere GPT do with the selected text?, , 460, 160
    if ErrorLevel
        return
    if (Trim(instruction) = "") {
        ShowError("Enter an instruction before submitting.")
        return
    }

    systemPrompt := "Transform the supplied text according to the user's instruction. Return only the transformed text."
    requestText := "Instruction:`n" . instruction . "`n`nSelected text:`n" . selectedText
    answer := RequestCompletion(systemPrompt, requestText)
    if (answer != "")
        PasteText(answer)
}

CaptureSelection()
{
    savedClipboard := ClipboardAll
    Clipboard := ""
    SendInput, ^c
    ClipWait, 1

    if ErrorLevel {
        Clipboard := savedClipboard
        VarSetCapacity(savedClipboard, 0)
        ShowError("No text was copied. Select some text and try again.")
        return ""
    }

    selectedText := Clipboard
    Clipboard := savedClipboard
    VarSetCapacity(savedClipboard, 0)
    return selectedText
}

PasteText(text)
{
    savedClipboard := ClipboardAll
    Clipboard := text
    ClipWait, 1
    SendInput, ^v
    Sleep, 150
    Clipboard := savedClipboard
    VarSetCapacity(savedClipboard, 0)
}

RequestCompletion(systemPrompt, userPrompt)
{
    global ACTIVE_PROFILE, PROFILES

    if (ACTIVE_PROFILE = "Custom")
        RefreshCustomProfile()

    profile := PROFILES[ACTIVE_PROFILE]
    apiKey := GetApiKey(profile.keySection)
    if (apiKey = "")
        return ""

    payload := BuildRequestJson(profile.model, systemPrompt, userPrompt)

    try {
        request := ComObjCreate("WinHttp.WinHttpRequest.5.1")
        request.SetTimeouts(10000, 10000, 30000, 60000)
        request.Open("POST", profile.endpoint, false)
        request.SetRequestHeader("Content-Type", "application/json")
        request.SetRequestHeader("Authorization", "Bearer " . apiKey)
        request.Send(payload)
    } catch error {
        ShowError("The request could not be sent.`n`n" . error.Message)
        return ""
    }

    status := request.Status
    if (status < 200 || status >= 300) {
        message := SubStr(request.ResponseText, 1, 600)
        ShowError("The API returned HTTP " . status . ".`n`n" . message)
        return ""
    }

    try {
        return ExtractAssistantText(request.ResponseText)
    } catch error {
        ShowError("The API response could not be read.`n`n" . error.Message)
        return ""
    }
}

GetApiKey(sectionName)
{
    global APP_NAME, SETTINGS_PATH

    IniRead, apiKey, %SETTINGS_PATH%, %sectionName%, API_KEY,
    if (apiKey != "" && apiKey != "ERROR")
        return apiKey

    prompt := "Enter the API key for the " . sectionName . " profile. It will be stored only in settings.ini on this computer."
    InputBox, apiKey, %APP_NAME%, %prompt%, HIDE, 460, 170
    if ErrorLevel
        return ""
    if (Trim(apiKey) = "") {
        ShowError("An API key is required for this profile.")
        return ""
    }

    IniWrite, %apiKey%, %SETTINGS_PATH%, %sectionName%, API_KEY
    return apiKey
}

BuildRequestJson(model, systemPrompt, userPrompt)
{
    quote := Chr(34)
    return "{" . quote . "model" . quote . ":" . JsonString(model)
        . "," . quote . "messages" . quote . ":[{"
        . quote . "role" . quote . ":" . JsonString("system") . ","
        . quote . "content" . quote . ":" . JsonString(systemPrompt) . "},{"
        . quote . "role" . quote . ":" . JsonString("user") . ","
        . quote . "content" . quote . ":" . JsonString(userPrompt) . "}],"
        . quote . "temperature" . quote . ":0.4}"
}

JsonString(value)
{
    slash := "\"
    quote := Chr(34)
    value := StrReplace(value, slash, slash . slash)
    value := StrReplace(value, quote, slash . quote)
    value := StrReplace(value, "`b", "\b")
    value := StrReplace(value, "`f", "\f")
    value := StrReplace(value, "`n", "\n")
    value := StrReplace(value, "`r", "\r")
    value := StrReplace(value, "`t", "\t")
    return quote . value . quote
}

ExtractAssistantText(responseJson)
{
    static document := ""

    if !IsObject(document) {
        document := ComObjCreate("htmlfile")
        document.write("<meta http-equiv=""X-UA-Compatible"" content=""IE=Edge"">")
        script := "function antiShieldExtract(text) {"
            . "var data = JSON.parse(text);"
            . "if (data.error) throw new Error(data.error.message || 'API error');"
            . "if (!data.choices || !data.choices.length || !data.choices[0].message) "
            . "throw new Error('No assistant message was returned.');"
            . "return data.choices[0].message.content || '';"
            . "}"
        document.parentWindow.execScript(script, "JScript")
    }

    return document.parentWindow.antiShieldExtract(responseJson)
}

ShowError(message)
{
    global APP_NAME
    MsgBox, 16, %APP_NAME%, %message%
}
