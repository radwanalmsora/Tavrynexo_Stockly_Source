[Setup]
AppName=Tavrynexo Stockly
AppVersion=1.0.0
AppPublisher=Tavrynexo
DefaultDirName={autopf}\Tavrynexo Stockly
DefaultGroupName=Tavrynexo Stockly
OutputDir=installer_out
OutputBaseFilename=Tavrynexo_Stockly_Setup
Compression=lzma
SolidCompression=yes
ArchitecturesInstallIn64BitMode=x64compatible

[Files]
Source: "build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion

[Icons]
Name: "{autodesktop}\Tavrynexo Stockly"; Filename: "{app}\tavrynexo_stockly.exe"
Name: "{group}\Tavrynexo Stockly"; Filename: "{app}\tavrynexo_stockly.exe"

[Run]
Filename: "{app}\tavrynexo_stockly.exe"; Description: "تشغيل البرنامج"; Flags: nowait postinstall skipifsilent
