; VoiceBridge installer - Inno Setup 6
;
; Ships ONLY the app payload, the pinned uv and the dependency locks (~38 MB). Python, the venv, every dependency and the
; Whisper model are fetched on the target host by vb_bootstrap.exe, which picks a
; GPU or CPU profile from what the machine actually has. That keeps one installer
; valid for an RTX box and a GPU-less laptop alike.
;
; Build:  ISCC.exe installer\VoiceBridge.iss
; Output: installer\Output\parlaconclaudio-voice-bridge-Setup-<version>.exe

#define AppName        "parlaconclaudio - voice-bridge"
#define AppVersion     "1.1.7"
#define AppPublisher   "Frisco"
#define AppExeName     "VoiceBridge.exe"
#define BootstrapExe   "vb_bootstrap.exe"
; Scheduled task that starts the bridge at sign-in. Same name as TASK_NAME in
; src/voice_bridge/autostart.py, which creates it (installer, tray toggle).
#define AutostartTask  "parlaconclaudio-voice-bridge"

[Setup]
AppId={{7B3C1E42-9D5A-4F18-A6C7-2E8B4D1F9A03}
AppName={#AppName}
UninstallDisplayName={#AppName}
AppVersion={#AppVersion}
AppPublisher={#AppPublisher}
VersionInfoVersion=1.1.7.0

; Per-user install: no UAC prompt, and - crucially - the venv created after the
; install stays writable, so repair and upgrade never need elevation.
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
; Keep the stable application identity and reuse its previous install directory.
DefaultDirName={localappdata}\Programs\VoiceBridge
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
AllowNoIcons=yes
DisableWelcomePage=no

OutputDir=Output
OutputBaseFilename=parlaconclaudio-voice-bridge-Setup-{#AppVersion}
SetupIconFile=..\assets\voicebridge.ico
UninstallDisplayIcon={app}\assets\voicebridge.ico
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
WizardSizePercent=120,120
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible

[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"
Name: "it"; MessagesFile: "compiler:Languages\Italian.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked
Name: "autostart"; Description: "{cm:AutostartTaskLabel}"; GroupDescription: "{cm:StartupGroup}"; Flags: unchecked
Name: "claudehooks"; Description: "{cm:ClaudeHooksTask}"; GroupDescription: "{cm:HooksGroup}"
Name: "codexhooks"; Description: "{cm:CodexHooksTask}"; GroupDescription: "{cm:HooksGroup}"

[Files]
Source: "..\{#AppExeName}";  DestDir: "{app}"; Flags: ignoreversion
Source: "{#BootstrapExe}";   DestDir: "{app}"; Flags: ignoreversion
Source: "..\src\*";          DestDir: "{app}\src";     Flags: ignoreversion recursesubdirs createallsubdirs; Excludes: "__pycache__,*.pyc"
Source: "..\scripts\*";      DestDir: "{app}\scripts"; Flags: ignoreversion recursesubdirs createallsubdirs; Excludes: "__pycache__,*.pyc"
; Only the base pack ships in the installer: the others are add-ons downloaded on
; demand from the "addons" GitHub release (src/voice_bridge/addons.py).
Source: "..\sounds\r2d2\*";  DestDir: "{app}\sounds\r2d2"; Flags: ignoreversion
Source: "..\assets\*";       DestDir: "{app}\assets";  Flags: ignoreversion
Source: "..\README.md";      DestDir: "{app}"; Flags: ignoreversion
Source: "..\LICENSE";        DestDir: "{app}"; Flags: ignoreversion
Source: "..\docs\releases\1.1.7.md"; DestDir: "{app}\docs\releases"; Flags: ignoreversion
; Required: the pinned uv (scripts\build_exe.ps1 fetches it into installer\bin\ and
; checks its SHA-256). The bootstrapper never downloads uv, so ISCC must fail
; without it rather than produce an installer that cannot build the runtime.
Source: "bin\uv.exe";        DestDir: "{app}\bin"; Flags: ignoreversion
; Hashed dependency locks (scripts\lock_deps.py). Same relative path as in the
; repo, so vb_bootstrap finds them under <root>\installer\ either way.
Source: "requirements-base.lock"; DestDir: "{app}\installer"; Flags: ignoreversion
Source: "requirements-gpu.lock";  DestDir: "{app}\installer"; Flags: ignoreversion

[Icons]
Name: "{group}\{#AppName}";           Filename: "{app}\{#AppExeName}"; IconFilename: "{app}\assets\voicebridge.ico"
Name: "{group}\Repair runtime";       Filename: "{app}\{#BootstrapExe}"; Parameters: "--root ""{app}"""; IconFilename: "{app}\assets\voicebridge.ico"
Name: "{autodesktop}\{#AppName}";     Filename: "{app}\{#AppExeName}"; IconFilename: "{app}\assets\voicebridge.ico"; Tasks: desktopicon
; No Startup-folder shortcut any more: the "autostart" task registers a per-user
; Task Scheduler logon task instead (restart on failure, no time limit), from
; [Code] ApplyAutostart once the venv exists. Toggle later from the tray menu.

[Run]
; The runtime bootstrap is NOT here: [Run] ignores exit codes, so a failed
; bootstrap used to end with "Launch" and a launcher that cannot find the venv.
; It runs from [Code] (CurStepChanged/ssPostInstall -> RunBootstrap), which
; checks the exit code. Launch is offered only if the bootstrap succeeded.
Filename: "{app}\{#AppExeName}"; Description: "{cm:LaunchProgram,{#AppName}}"; \
  Flags: nowait postinstall skipifsilent; Check: BootstrapSucceeded

[UninstallRun]
; Remove the Claude Code / Codex voice hooks that run from {app} (venv python or
; scripts\notify-tts.py): left behind they fail on every agent event. Hooks that
; run from elsewhere stay. Runs before [UninstallDelete], while the exe exists.
Filename: "{app}\{#BootstrapExe}"; Parameters: "--root ""{app}"" --disconnect-hooks --no-pause"; \
  Flags: runhidden waituntilterminated; RunOnceId: "DisconnectVoiceHooks"
; Remove the logon task. schtasks directly, not the venv: it may already be gone.
; Exit code 1 (task absent, e.g. autostart was off) is harmless here.
Filename: "{sys}\schtasks.exe"; Parameters: "/Delete /TN ""{#AutostartTask}"" /F"; \
  Flags: runhidden waituntilterminated; RunOnceId: "DeleteAutostartTask"
; Remove the autostart fallback (per-user Run value, written when the task could
; not be registered; RUN_KEY_PATH/RUN_VALUE_NAME in autostart.py). Exit 1 = absent.
Filename: "{sys}\reg.exe"; Parameters: "delete ""HKCU\Software\Microsoft\Windows\CurrentVersion\Run"" /v ""{#AutostartTask}"" /f"; \
  Flags: runhidden waituntilterminated; RunOnceId: "DeleteAutostartRunValue"

[UninstallDelete]
; Created after install, so Inno does not track them. src/ and scripts/ are wiped
; whole rather than per-__pycache__: Python scatters .pyc through every subpackage
; and listing them one by one leaves residue behind the first time one is added.
Type: filesandordirs; Name: "{app}\venv"
Type: filesandordirs; Name: "{app}\src"
Type: filesandordirs; Name: "{app}\scripts"
Type: files;          Name: "{app}\install-state.json"
Type: files;          Name: "{app}\bootstrap.log"
Type: files;          Name: "{app}\voicebridge.log"
Type: files;          Name: "{app}\voicebridge_debug.log"
; Dictated text (history.py): private, so it does not outlive the app.
Type: files;          Name: "{localappdata}\ParlaConClaudio\history.jsonl"
Type: dirifempty;     Name: "{localappdata}\ParlaConClaudio"

[Messages]
en.WelcomeLabel2=Dictate into the active application: press Ctrl+Alt+Space to start, then press it again to transcribe and paste.%n%nOpen the control panel from the tray icon to check status, microphone and engine. Dictation works on any PC: local Whisper on an NVIDIA GPU, on the processor without one, or a cloud provider.%n%nOptional voice hooks announce when Claude Code or Codex finishes or needs your attention. Choose each integration separately on the next pages.%n%nNew in 1.1.7: Voice alerts > Announcement language, separate from the interface language. Since 1.1.6: Recognition > Local CPU dictates on the processor even with an NVIDIA GPU. Since 1.1.5: optional administrator mode (app window > Personalize > System) so the dictation keys and paste also work in terminals opened as administrator; Windows asks once and upgrades keep it. Since 1.1.4: the Dictation tile in the quick controls stays open while listening and closes when you stop; double-click the tray icon to start and stop dictation; without an NVIDIA GPU you can choose Fast or More accurate dictation, with measured times on the page. Since 1.1.3: voice alerts that arrive together keep their order. Since 1.1.2: when several projects announce together you hear one chime, then one voice per project in turn, who needs help first; no announcement is lost. Since 1.1.1: the microphone list shows each active Windows microphone once, by its full name, and the choice survives plugging devices in and out. Since 1.1.0: quick controls redrawn as one surface, so pages, theme and language switch in one step and twice as fast; the API keys connection check shows its result in the page. Since 1.0.23: equaliser tray logo (default) and an app window organised by topic: Dictation, Voice alerts, API keys, Personalize. Since 1.0.21: new flat logo that moves only while working, with seven styles to choose from in the app window; API keys set from a dialog that checks them first, and the key card shows remaining budget, renewal and expiry on hover. Since 1.0.20: dictation without an NVIDIA GPU, faster text correction, API keys in Windows Credential Manager, dictated text kept out of clipboard history, extra sound packs as add-ons downloaded on demand. Since 1.0.19: voice announcements speak the interface language; Theme and Language tiles switch faster and without flicker. Since 1.0.18: interface in Italian, English or Brazilian Portuguese, light/dark theme choice, dictation history on the Home page, keys and/or mouse button to dictate, your own OpenRouter key for text correction. Since 1.0.17: the volume sliders change the voice already speaking. Since 1.0.16: quick controls and app window switch pages without flicker. Since 1.0.15: light/dark theme follows Windows while the app runs. Since 1.0.14: Settings-style app window (right click on the tray icon), your choice of dictation key combination or mouse button, clipboard-only option and separate voice volume. Close any running version before upgrading. This installer updates the normal application; TEST installations stay separate.
it.WelcomeLabel2=Detta nell'applicazione attiva: premi Ctrl+Alt+Spazio per iniziare, poi di nuovo per trascrivere e incollare.%n%nApri il pannello dall'icona nella tray per controllare stato, microfono e motore. La dettatura funziona su qualsiasi PC: Whisper in locale su GPU NVIDIA, sul processore se manca, oppure un provider cloud.%n%nGli hook vocali opzionali avvisano quando Claude Code o Codex termina o richiede attenzione. Puoi scegliere separatamente i due collegamenti nelle prossime pagine.%n%nNovita' 1.1.7: Avvisi vocali > Lingua degli avvisi, separata dalla lingua dell'interfaccia. Dalla 1.1.6: Riconoscimento > CPU locale detta sul processore anche con una GPU NVIDIA. Dalla 1.1.5: modalita' amministratore facoltativa (finestra dell'app > Personalizza > Sistema) perche' i tasti per dettare e l'incolla funzionino anche nei terminali aperti come amministratore; Windows chiede conferma una volta e gli aggiornamenti la mantengono. Dalla 1.1.4: il riquadro Dettatura dei comandi rapidi resta aperto mentre ascolta e si chiude quando fermi; doppio clic sull'icona nella tray per avviare e fermare la dettatura; senza GPU NVIDIA puoi scegliere dettatura Veloce o Piu' precisa, con i tempi misurati nella pagina. Dalla 1.1.3: gli avvisi vocali arrivati insieme mantengono il loro ordine. Dalla 1.1.2: quando piu' progetti avvisano insieme senti un solo suono, poi una voce per progetto una dopo l'altra, prima chi chiede aiuto; nessun annuncio si perde. Dalla 1.1.1: la lista dei microfoni mostra una volta sola ogni microfono attivo di Windows, con il nome completo, e la scelta resta valida anche collegando e scollegando dispositivi. Dalla 1.1.0: comandi rapidi ridisegnati come un'unica superficie, quindi pagine, tema e lingua cambiano in un colpo solo e in meta' tempo; la verifica della connessione nelle Chiavi API mostra il risultato nella pagina. Dalla 1.0.23: logo a equalizzatore (predefinito) e finestra dell'app organizzata per argomento: Dettatura, Avvisi vocali, Chiavi API, Personalizza. Dalla 1.0.21: nuovo logo flat che si muove solo mentre lavora, con sette stili a scelta nella finestra dell'app; chiavi API impostate da una finestra che le verifica prima di salvarle, e passando il mouse sulla chiave si vedono plafond residuo, rinnovo e scadenza. Dalla 1.0.20: dettatura anche senza GPU NVIDIA, correzione del testo piu' rapida, chiavi API in Gestione credenziali di Windows, testo dettato fuori dalla cronologia degli appunti, pacchetti suoni aggiuntivi scaricabili a richiesta. Dalla 1.0.19: gli annunci vocali parlano la lingua dell'interfaccia; i riquadri Tema e Lingua cambiano piu' in fretta e senza sfarfallio. Dalla 1.0.18: interfaccia in italiano, inglese o portoghese brasiliano, scelta del tema chiaro/scuro, storico delle dettature nella Home, tasti e/o tasto del mouse per dettare, la tua chiave OpenRouter per la correzione del testo. Dalla 1.0.17: gli slider del volume cambiano anche la voce che sta parlando. Dalla 1.0.16: comandi rapidi e finestra cambiano pagina senza sfarfallio. Dalla 1.0.15: tema chiaro/scuro che segue Windows anche con l'app aperta. Dalla 1.0.14: finestra in stile Impostazioni (clic destro sull'icona), combinazione di tasti o tasto del mouse a scelta per dettare, opzione solo appunti e volume voci separato. Chiudi ogni versione in esecuzione prima di aggiornare. Il setup aggiorna l'app normale; le installazioni TEST restano separate.

[CustomMessages]
en.StartupGroup=Windows sign-in
it.StartupGroup=Accesso a Windows
en.AutostartTaskLabel=Start the app when I sign in
it.AutostartTaskLabel=Avvia l'app all'accesso a Windows
en.HooksGroup=Optional voice notifications (existing hooks are kept if unchecked)
it.HooksGroup=Avvisi vocali opzionali (se deselezionati, gli hook esistenti restano invariati)
en.ClaudeHooksTask=Connect Claude Code voice hooks
it.ClaudeHooksTask=Collega gli hook vocali di Claude Code
en.CodexHooksTask=Connect Codex voice hooks (manual trust in /hooks)
it.CodexHooksTask=Collega gli hook vocali di Codex (approvazione manuale in /hooks)
en.ProfileTitle=Transcription on this computer
it.ProfileTitle=Trascrizione su questo computer
en.ProfileSubtitle=Choose what to download. Cloud providers must be configured after setup with your API keys.
it.ProfileSubtitle=Scegli cosa scaricare. Configura i provider cloud dopo il setup con le tue chiavi API.
en.ProfileHelp=Local dictation requires a supported NVIDIA GPU. Without one, configure a cloud provider from the tray menu after setup. Cloud transcription sends audio to that provider.
it.ProfileHelp=La dettatura locale richiede una GPU NVIDIA compatibile. Senza GPU, configura un provider cloud dal menu tray dopo il setup. La trascrizione cloud invia l'audio al provider.
en.ProfileAuto=Automatic - use detected hardware (recommended)
it.ProfileAuto=Automatico - usa l'hardware rilevato (consigliato)
en.ProfileGpu=Local GPU - CUDA (adds about 1.6 GB of libraries)
it.ProfileGpu=GPU locale - CUDA (aggiunge circa 1,6 GB di librerie)
en.ProfileCpu=Base without CUDA - configure a cloud provider to dictate
it.ProfileCpu=Base senza CUDA - configura un provider cloud per dettare
en.ProfileCloud=Cloud dependencies only - configure Groq / Deepgram after setup
it.ProfileCloud=Solo dipendenze cloud - configura Groq / Deepgram dopo il setup
en.AutoGpu=Automatic - local GPU detected (recommended)
it.AutoGpu=Automatico - GPU locale rilevata (consigliato)
en.AutoCpu=Automatic - base without CUDA; configure a cloud provider
it.AutoCpu=Automatico - base senza CUDA; configura un provider cloud
en.HookFinish=Voice hooks were requested. Check bootstrap.log for the result. Restart Claude Code / Codex; in Codex open /hooks and manually review and trust new voice hooks. Setup never approves them for you or installs either CLI.
it.HookFinish=Collegamento hook vocali richiesto: verifica l'esito in bootstrap.log. Riavvia Claude Code / Codex; in Codex apri /hooks, verifica e approva manualmente i nuovi hook vocali. Il setup non li approva e non installa le CLI.
en.InspectHardware=Inspecting hardware...
it.InspectHardware=Rilevamento hardware...
; No accented letters on purpose: this file stays plain ASCII.
en.BootstrapStatus=Downloading and configuring the runtime (this takes a few minutes)...
it.BootstrapStatus=Download e configurazione del runtime in corso (richiede qualche minuto)...
en.BootstrapFailed=The runtime setup did not complete (exit code %1).%n%n%2%n%nFull log:%n%3%n%n{#AppName} cannot start until this is fixed. To retry:%nStart > {#AppName} > Repair runtime
it.BootstrapFailed=La configurazione del runtime non si e' conclusa (codice di uscita %1).%n%n%2%n%nLog completo:%n%3%n%n{#AppName} non potra' avviarsi finche' non viene risolto. Per riprovare:%nStart > {#AppName} > Repair runtime
en.BootstrapReasonBlocked=Windows blocked a program the setup needs (Smart App Control / Application Control / antivirus): uv.exe and python.exe are unsigned downloads. If Smart App Control is on, turn it off in Windows Security > App & browser control, or allow the file in your antivirus.
it.BootstrapReasonBlocked=Windows ha bloccato un programma necessario al setup (Smart App Control / Controllo applicazioni / antivirus): uv.exe e python.exe sono download senza firma digitale. Se Smart App Control risulta attivo, disattivalo in Sicurezza di Windows > Controllo app e browser, oppure consenti il file nell'antivirus.
en.BootstrapReasonPermission=Access denied while writing the runtime. Quit {#AppName} if it is running (tray icon > Exit) and check that the install folder is not read-only or locked by sync/antivirus. No administrator rights are needed.
it.BootstrapReasonPermission=Accesso negato durante la scrittura del runtime. Chiudi {#AppName} se in esecuzione (icona nel tray > Exit) e verifica che la cartella di installazione non sia in sola lettura o bloccata da sync/antivirus. Non servono diritti di amministratore.
en.BootstrapReasonNoPayload=The application files were not found in the install folder. Run this setup again.
it.BootstrapReasonNoPayload=I file dell'applicazione non sono stati trovati nella cartella di installazione. Esegui di nuovo questo setup.
en.BootstrapReasonGeneric=A download or a package install failed (network, or a package that could not be installed). The log shows the exact error.
it.BootstrapReasonGeneric=Un download o l'installazione di un pacchetto non sono riusciti (rete, oppure pacchetto non installabile). Il log riporta l'errore esatto.
en.BootstrapNoLog=The runtime builder exited (code %1) without writing its log, so it most likely could not run at all: Smart App Control or an antivirus blocking the unsigned vb_bootstrap.exe is the usual cause.%n%nIf Smart App Control is on, turn it off in Windows Security > App & browser control, then run:%nStart > {#AppName} > Repair runtime
it.BootstrapNoLog=Il configuratore del runtime e' terminato (codice %1) senza scrivere il log, quindi con ogni probabilita' non e' riuscito nemmeno a partire: di solito e' Smart App Control o un antivirus che blocca vb_bootstrap.exe, privo di firma digitale.%n%nSe Smart App Control risulta attivo, disattivalo in Sicurezza di Windows > Controllo app e browser, poi esegui:%nStart > {#AppName} > Repair runtime
en.BootstrapNotStarted=Setup could not start the runtime builder:%n%1%n%nWindows error %2: %3%n%nThis usually means Smart App Control (or another application-control policy / antivirus) blocked it: vb_bootstrap.exe is not digitally signed. Turn Smart App Control off in Windows Security > App & browser control, then run:%nStart > {#AppName} > Repair runtime
it.BootstrapNotStarted=Il setup non ha potuto avviare il configuratore del runtime:%n%1%n%nErrore Windows %2: %3%n%nDi solito significa che Smart App Control (o un'altra policy di controllo applicazioni / antivirus) l'ha bloccato: vb_bootstrap.exe non ha firma digitale. Disattiva Smart App Control in Sicurezza di Windows > Controllo app e browser, poi esegui:%nStart > {#AppName} > Repair runtime
en.AutostartFailed=Could not register the sign-in task (code %1). The app works; enable "Start at sign-in" later from its tray menu.
it.AutostartFailed=Impossibile registrare l'avvio all'accesso (codice %1). L'app funziona; attiva "Avvio automatico all'accesso" in seguito dal menu nel tray.

[Code]
const
  { Exit codes of installer/vb_bootstrap.py (EXIT_* there). }
  BOOT_OK         = 0;
  BOOT_NO_PAYLOAD = 2;
  BOOT_PERMISSION = 3;
  BOOT_BLOCKED    = 4;

var
  ProfilePage: TInputOptionWizardPage;
  DetectedInfo: String;
  RecommendedProfile: String;
  BootstrapOk: Boolean;

{ Minimal JSON string reader - the probe output is a flat, machine-written object,
  so a full parser would be overkill here. }
function ReadJsonString(const Json, Key: String): String;
var
  P, Q: Integer;
  Needle: String;
begin
  Result := '';
  Needle := '"' + Key + '":';
  P := Pos(Needle, Json);
  if P = 0 then Exit;
  P := P + Length(Needle);
  while (P <= Length(Json)) and (Json[P] = ' ') do Inc(P);
  if (P <= Length(Json)) and (Json[P] = '"') then
  begin
    Inc(P);
    Q := P;
    while (Q <= Length(Json)) and (Json[Q] <> '"') do Inc(Q);
    Result := Copy(Json, P, Q - P);
  end
  else
  begin
    Q := P;
    while (Q <= Length(Json)) and (Json[Q] <> ',') and (Json[Q] <> #10) and (Json[Q] <> '}') do Inc(Q);
    Result := Trim(Copy(Json, P, Q - P));
  end;
end;

{ Run the shared probe from the extracted payload and read back its verdict. }
procedure DetectHardware;
var
  TmpJson, Json, GpuName, Vram, Reason: String;
  RawJson: AnsiString;  { LoadStringFromFile only accepts AnsiString }
  ResultCode: Integer;
begin
  RecommendedProfile := 'cpu';
  DetectedInfo := 'Hardware detection did not run.';

  ExtractTemporaryFile('{#BootstrapExe}');
  TmpJson := ExpandConstant('{tmp}\vbprobe.json');

  if not Exec(ExpandConstant('{tmp}\{#BootstrapExe}'),
              '--root "' + ExpandConstant('{app}') + '" --probe-json "' + TmpJson + '"',
              '', SW_HIDE, ewWaitUntilTerminated, ResultCode) then
  begin
    DetectedInfo := 'Could not detect hardware; base dependencies selected. Configure a cloud provider after setup.';
    Exit;
  end;

  if not LoadStringFromFile(TmpJson, RawJson) then Exit;
  Json := String(RawJson);

  RecommendedProfile := ReadJsonString(Json, 'recommended');
  if RecommendedProfile = '' then RecommendedProfile := 'cpu';

  GpuName := ReadJsonString(Json, 'gpu_name');
  Vram    := ReadJsonString(Json, 'vram_mb');
  Reason  := ReadJsonString(Json, 'reason');

  DetectedInfo := 'Detected: ' + GpuName + ' (' + Vram + ' MB VRAM)' + #13#10 +
                  'Model: ' + ReadJsonString(Json, 'model') +
                  '  Precision: ' + ReadJsonString(Json, 'compute_type') + #13#10 +
                  Reason;
end;

procedure InitializeWizard;
begin
  ProfilePage := CreateInputOptionPage(wpSelectTasks,
    CustomMessage('ProfileTitle'), CustomMessage('ProfileSubtitle'),
    CustomMessage('ProfileHelp'), True, False);
  ProfilePage.Add(CustomMessage('ProfileAuto'));
  ProfilePage.Add(CustomMessage('ProfileGpu'));
  ProfilePage.Add(CustomMessage('ProfileCpu'));
  ProfilePage.Add(CustomMessage('ProfileCloud'));
  ProfilePage.SelectedValueIndex := 0;
end;

function NextButtonClick(CurPageID: Integer): Boolean;
begin
  Result := True;
  // Detect once, right before showing the choice page.
  if CurPageID = wpSelectTasks then
  begin
    WizardForm.StatusLabel.Caption := CustomMessage('InspectHardware');
    DetectHardware;
    ProfilePage.SubCaptionLabel.Caption := DetectedInfo;
    if RecommendedProfile = 'gpu' then
      ProfilePage.CheckListBox.ItemCaption[0] :=
        CustomMessage('AutoGpu')
    else
      ProfilePage.CheckListBox.ItemCaption[0] :=
        CustomMessage('AutoCpu');
  end;
end;

function GetChosenProfile(Param: String): String;
begin
  case ProfilePage.SelectedValueIndex of
    1: Result := 'gpu';
    2: Result := 'cpu';
    3: Result := 'cloud';
  else
    Result := 'auto';
  end;
end;

{ Message text with %n turned into real line breaks. }
function Msg(const Text: String): String;
begin
  Result := Text;
  StringChangeEx(Result, '%n', #13#10, True);
end;

{ Size of the bootstrap log, -1 if absent. Compared before/after the run to tell
  "ran and failed" (log grew) from "never got to run" (log untouched). }
function LogSize(const Path: String): Integer;
begin
  if not FileSize(Path, Result) then
    Result := -1;
end;

{ Decision tree, in order:
    1. Exec itself fails       -> Windows refused to start the exe (Smart App Control,
                                  antivirus, policy): BootstrapNotStarted + Win32 error
    2. exit 0                  -> success: the Finished page offers to launch
    3. non-zero, log untouched -> the exe started but died before logging (e.g. the
                                  PyInstaller bootloader was blocked): BootstrapNoLog
    4. non-zero, log written   -> BootstrapFailed, reason picked by exit code
  The console stays visible (SW_SHOW): pip output is the user's only live clue if a
  wheel fails, and hiding it would turn a fixable error into a silent one. On a
  failure the bootstrapper waits for Enter in that console, unless setup is silent. }
procedure RunBootstrap;
var
  Exe, Params, LogPath, Reason, Text: String;
  ResultCode, SizeBefore: Integer;
begin
  BootstrapOk := False;
  Exe := ExpandConstant('{app}\{#BootstrapExe}');
  LogPath := ExpandConstant('{app}\bootstrap.log');
  Params := '--root "' + ExpandConstant('{app}') + '" --profile ' + GetChosenProfile('');
  if WizardIsTaskSelected('claudehooks') then
    Params := Params + ' --claude-hooks yes'
  else
    Params := Params + ' --claude-hooks no';
  if WizardIsTaskSelected('codexhooks') then
    Params := Params + ' --codex-hooks yes'
  else
    Params := Params + ' --codex-hooks no';
  if WizardSilent then
    Params := Params + ' --no-pause';

  WizardForm.StatusLabel.Caption := CustomMessage('BootstrapStatus');
  SizeBefore := LogSize(LogPath);
  Log('Running bootstrap: ' + Exe + ' ' + Params);

  if not Exec(Exe, Params, ExpandConstant('{app}'), SW_SHOW, ewWaitUntilTerminated, ResultCode) then
  begin
    Log('Bootstrap could not start, Win32 error ' + IntToStr(ResultCode));
    { No line may start with "[" in [Code]: ISCC would read it as a section tag. }
    Text := FmtMessage(CustomMessage('BootstrapNotStarted'), [Exe, IntToStr(ResultCode), SysErrorMessage(ResultCode)]);
    SuppressibleMsgBox(Msg(Text), mbCriticalError, MB_OK, IDOK);
    Exit;
  end;

  Log('Bootstrap exit code ' + IntToStr(ResultCode));
  if ResultCode = BOOT_OK then
  begin
    BootstrapOk := True;
    Exit;
  end;

  if LogSize(LogPath) = SizeBefore then
  begin
    Text := FmtMessage(CustomMessage('BootstrapNoLog'), [IntToStr(ResultCode)]);
    SuppressibleMsgBox(Msg(Text), mbCriticalError, MB_OK, IDOK);
    Exit;
  end;

  case ResultCode of
    BOOT_NO_PAYLOAD: Reason := CustomMessage('BootstrapReasonNoPayload');
    BOOT_PERMISSION: Reason := CustomMessage('BootstrapReasonPermission');
    BOOT_BLOCKED:    Reason := CustomMessage('BootstrapReasonBlocked');
  else
    Reason := CustomMessage('BootstrapReasonGeneric');
  end;
  Text := FmtMessage(CustomMessage('BootstrapFailed'), [IntToStr(ResultCode), Reason, LogPath]);
  SuppressibleMsgBox(Msg(Text), mbError, MB_OK, IDOK);
end;

{ Autostart = per-user logon task, created/removed by src.voice_bridge.autostart
  (the same code as the tray toggle). Needs the venv, so it runs only after a
  successful bootstrap. Unchecked task -> disable, so an upgrade honours it.
  Best effort: a failure is logged and shown, never fails the install. }
procedure ApplyAutostart;
var
  PyW, Action, Params: String;
  ResultCode: Integer;
begin
  PyW := ExpandConstant('{app}\venv\Scripts\pythonw.exe');
  if WizardIsTaskSelected('autostart') then
    Action := 'enable'
  else
    Action := 'disable';
  Params := '-m src.voice_bridge.autostart ' + Action + ' --root "' + ExpandConstant('{app}') + '"';
  Log('Autostart: ' + PyW + ' ' + Params);
  if not Exec(PyW, Params, ExpandConstant('{app}'), SW_HIDE, ewWaitUntilTerminated, ResultCode) then
  begin
    Log('Autostart could not start, Win32 error ' + IntToStr(ResultCode));
    ResultCode := -1;
  end
  else
    Log('Autostart exit code ' + IntToStr(ResultCode));
  if (ResultCode <> 0) and (Action = 'enable') then
    SuppressibleMsgBox(FmtMessage(CustomMessage('AutostartFailed'), [IntToStr(ResultCode)]),
      mbError, MB_OK, IDOK);
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then
  begin
    RunBootstrap;
    if BootstrapOk then
      ApplyAutostart;
  end;
end;

{ Check: of the "Launch" postinstall entry. }
function BootstrapSucceeded: Boolean;
begin
  Result := BootstrapOk;
end;

procedure CurPageChanged(CurPageID: Integer);
begin
  if (CurPageID = wpFinished) and BootstrapOk and
     (WizardIsTaskSelected('claudehooks') or WizardIsTaskSelected('codexhooks')) then
    WizardForm.FinishedLabel.Caption := WizardForm.FinishedLabel.Caption + #13#10 + #13#10 +
      CustomMessage('HookFinish');
end;
