[Setup]
AppName=PulseTrack
AppVersion=1.0.0
AppPublisher=Timur Chernykh
DefaultDirName={autopf}\PulseTrack
DefaultGroupName=PulseTrack
UninstallDisplayIcon={app}\pulsetrack.exe
Compression=lzma2
SolidCompression=yes
OutputDir=..\
OutputBaseFilename=PulseTrack-Windows-Setup-x64
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=lowest

[Languages]
Name: "russian"; MessagesFile: "compiler:Languages\Russian.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\PulseTrack"; Filename: "{app}\pulsetrack.exe"
Name: "{autodesktop}\PulseTrack"; Filename: "{app}\pulsetrack.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\pulsetrack.exe"; Description: "{cm:LaunchProgram,PulseTrack}"; Flags: nowait postinstall skipifsilent
