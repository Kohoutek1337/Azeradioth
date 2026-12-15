//! The helper's few words in the languages WoW has (German lives next to English in the code).
//! Columns: en, fr, es, it, pt, ru, ko, zh-CN, zh-TW.

pub const FR: usize = 1;
pub const ES: usize = 2;
pub const IT: usize = 3;
pub const PT: usize = 4;
pub const RU: usize = 5;
pub const KO: usize = 6;
pub const ZH_CN: usize = 7;
pub const ZH_TW: usize = 8;

/// The column for a Windows language id (LANGID); None for English and German.
pub fn column(langid: u16) -> Option<usize> {
    match langid & 0x3ff {
        0x0c => Some(FR),
        0x0a => Some(ES),
        0x10 => Some(IT),
        0x16 => Some(PT),
        0x19 => Some(RU),
        0x12 => Some(KO),
        0x04 => Some(if matches!(langid >> 10, 1 | 3 | 5) { ZH_TW } else { ZH_CN }),
        _ => None,
    }
}

pub fn lookup(col: usize, en: &str) -> Option<&'static str> {
    TABLE.iter().find(|r| r[0] == en).map(|r| r[col])
}

const TABLE: &[[&str; 9]] = &[
    ["Automatic", "Automatique", "Automático", "Automatico", "Automático", "Автоматически", "자동", "自动", "自動"],
    ["Azeradioth Helper is installed and running:", "Azeradioth Helper est installé et actif :", "Azeradioth Helper está instalado y en marcha:", "Azeradioth Helper è installato e attivo:", "O Azeradioth Helper está instalado e em execução:", "Azeradioth Helper установлен и работает:", "Azeradioth Helper가 설치되어 실행 중입니다:", "Azeradioth Helper 已安装并正在运行：", "Azeradioth Helper 已安裝並正在執行："],
    ["Azeradioth on GitHub", "Azeradioth sur GitHub", "Azeradioth en GitHub", "Azeradioth su GitHub", "Azeradioth no GitHub", "Azeradioth на GitHub", "GitHub의 Azeradioth", "GitHub 上的 Azeradioth", "GitHub 上的 Azeradioth"],
    ["Check for updates now", "Rechercher des mises à jour", "Buscar actualizaciones ahora", "Cerca aggiornamenti ora", "Procurar atualizações agora", "Проверить обновления", "지금 업데이트 확인", "立即检查更新", "立即檢查更新"],
    ["More", "Plus", "Más", "Altro", "Mais", "Ещё", "더 보기", "更多", "更多"],
    ["Music app", "Application musicale", "Aplicación de música", "App musicale", "App de música", "Музыкальное приложение", "음악 앱", "音乐应用", "音樂應用程式"],
    ["No music app found", "Aucune application musicale trouvée", "No se encontró ninguna aplicación de música", "Nessuna app musicale trovata", "Nenhum app de música encontrado", "Музыкальное приложение не найдено", "음악 앱을 찾을 수 없음", "未找到音乐应用", "找不到音樂應用程式"],
    ["Open log", "Ouvrir le journal", "Abrir registro", "Apri log", "Abrir log", "Открыть журнал", "로그 열기", "打开日志", "開啟記錄"],
    ["Preparing files for WoW\u{2026}", "Préparation des fichiers pour WoW\u{2026}", "Preparando archivos para WoW\u{2026}", "Preparazione dei file per WoW\u{2026}", "Preparando arquivos para o WoW\u{2026}", "Подготовка файлов для WoW\u{2026}", "WoW용 파일 준비 중\u{2026}", "正在为 WoW 准备文件\u{2026}", "正在為 WoW 準備檔案\u{2026}"],
    ["Quit", "Quitter", "Salir", "Esci", "Sair", "Выход", "종료", "退出", "結束"],
    ["Restart helper", "Redémarrer le helper", "Reiniciar el helper", "Riavvia l'helper", "Reiniciar o helper", "Перезапустить помощника", "도우미 다시 시작", "重启助手", "重新啟動助手"],
    ["Start with Windows", "Démarrer avec Windows", "Iniciar con Windows", "Avvia con Windows", "Iniciar com o Windows", "Запускать вместе с Windows", "Windows 시작 시 실행", "随 Windows 启动", "隨 Windows 啟動"],
    ["Uninstall helper\u{2026}", "Désinstaller le helper\u{2026}", "Desinstalar el helper\u{2026}", "Disinstalla l'helper\u{2026}", "Desinstalar o helper\u{2026}", "Удалить помощника\u{2026}", "도우미 제거\u{2026}", "卸载助手\u{2026}", "解除安裝助手\u{2026}"],
    ["Update automatically", "Mettre à jour automatiquement", "Actualizar automáticamente", "Aggiorna automaticamente", "Atualizar automaticamente", "Обновлять автоматически", "자동 업데이트", "自动更新", "自動更新"],
    ["Updated. Have fun!", "Mis à jour. Amuse-toi bien !", "Actualizado. ¡Que lo disfrutes!", "Aggiornato. Buon divertimento!", "Atualizado. Divirta-se!", "Обновлено. Приятной игры!", "업데이트되었습니다. 즐거운 시간 되세요!", "已更新。玩得开心！", "已更新。玩得開心！"],
    ["WoW: connected", "WoW : connecté", "WoW: conectado", "WoW: connesso", "WoW: conectado", "WoW: подключено", "WoW: 연결됨", "WoW：已连接", "WoW：已連線"],
    ["WoW: not running", "WoW : pas lancé", "WoW: no se está ejecutando", "WoW: non avviato", "WoW: não está em execução", "WoW: не запущен", "WoW: 실행 중 아님", "WoW：未运行", "WoW：未執行"],
    ["WoW: running, waiting for the addon", "WoW : lancé, en attente de l'addon", "WoW: en marcha, esperando al addon", "WoW: avviato, in attesa dell'addon", "WoW: em execução, aguardando o addon", "WoW: запущен, ожидание аддона", "WoW: 실행 중, 애드온 대기 중", "WoW：运行中，等待插件", "WoW：執行中，等待插件"],
    ["You have the newest version.", "Tu as la dernière version.", "Tienes la versión más reciente.", "Hai la versione più recente.", "Você tem a versão mais recente.", "У вас последняя версия.", "최신 버전입니다.", "你已是最新版本。", "你已是最新版本。"],
    ["A new version is downloaded. It installs itself as soon as WoW is closed.", "Une nouvelle version est téléchargée. Elle s'installera dès que WoW sera fermé.", "Se ha descargado una nueva versión. Se instalará en cuanto cierres WoW.", "È stata scaricata una nuova versione. Si installerà appena chiudi WoW.", "Uma nova versão foi baixada. Ela será instalada assim que o WoW for fechado.", "Новая версия загружена. Она установится, как только WoW будет закрыт.", "새 버전을 내려받았습니다. WoW를 닫으면 바로 설치됩니다.", "新版本已下载，关闭 WoW 后会自动安装。", "新版本已下載，關閉 WoW 後會自動安裝。"],
    ["Couldn't check for updates (no connection to GitHub?). See the log.", "Impossible de rechercher des mises à jour (pas de connexion à GitHub ?). Voir le journal.", "No se pudieron buscar actualizaciones (¿sin conexión con GitHub?). Consulta el registro.", "Impossibile cercare aggiornamenti (nessuna connessione a GitHub?). Vedi il log.", "Não foi possível procurar atualizações (sem conexão com o GitHub?). Veja o log.", "Не удалось проверить обновления (нет связи с GitHub?). Подробности в журнале.", "업데이트를 확인할 수 없습니다(GitHub 연결 없음?). 로그를 확인하세요.", "无法检查更新（无法连接 GitHub？）。请查看日志。", "無法檢查更新（無法連線 GitHub？）。請查看記錄。"],
    ["Runs here in the tray while you play. Right-click the icon to choose your music app, open the log or quit.", "Fonctionne ici, dans la zone de notification, pendant que tu joues. Clic droit sur l'icône : choisir l'application musicale, ouvrir le journal ou quitter.", "Funciona aquí, en la bandeja, mientras juegas. Clic derecho en el icono: elegir la aplicación de música, abrir el registro o salir.", "Resta qui nell'area di notifica mentre giochi. Clic destro sull'icona: scegli l'app musicale, apri il log o esci.", "Fica aqui na bandeja enquanto você joga. Clique com o botão direito no ícone para escolher o app de música, abrir o log ou sair.", "Работает здесь, в области уведомлений, пока вы играете. Правый клик по значку: выбрать музыкальное приложение, открыть журнал или выйти.", "플레이하는 동안 여기 알림 영역에서 실행됩니다. 아이콘을 오른쪽 클릭하면 음악 앱 선택, 로그 열기, 종료를 할 수 있습니다.", "游戏时它在通知区域运行。右键单击图标可选择音乐应用、打开日志或退出。", "遊戲時它在通知區域執行。右鍵按一下圖示可選擇音樂應用程式、開啟記錄或結束。"],
    ["The Azeradioth Helper was stopped and removed.", "Azeradioth Helper a été arrêté et supprimé.", "Azeradioth Helper se ha detenido y eliminado.", "Azeradioth Helper è stato chiuso e rimosso.", "O Azeradioth Helper foi encerrado e removido.", "Azeradioth Helper остановлен и удалён.", "Azeradioth Helper를 종료하고 제거했습니다.", "Azeradioth Helper 已停止并移除。", "Azeradioth Helper 已停止並移除。"],
    ["You find it in the tray (the icon near the clock). It starts with Windows and only works while WoW is running.\n\nPlay some music and type /reload in WoW.",
     "Tu le trouves dans la zone de notification (l'icône près de l'horloge). Il démarre avec Windows et ne travaille que pendant que WoW tourne.\n\nLance de la musique et tape /reload dans WoW.",
     "Lo encontrarás en la bandeja (el icono junto al reloj). Se inicia con Windows y solo trabaja mientras WoW está abierto.\n\nPon música y escribe /reload en WoW.",
     "Lo trovi nell'area di notifica (l'icona vicino all'orologio). Si avvia con Windows e lavora solo mentre WoW è aperto.\n\nMetti della musica e scrivi /reload in WoW.",
     "Você o encontra na bandeja (o ícone perto do relógio). Ele inicia com o Windows e só trabalha enquanto o WoW está aberto.\n\nToque uma música e digite /reload no WoW.",
     "Он находится в области уведомлений (значок рядом с часами). Запускается вместе с Windows и работает, только пока запущен WoW.\n\nВключите музыку и введите /reload в WoW.",
     "알림 영역(시계 옆 아이콘)에서 찾을 수 있습니다. Windows와 함께 시작되며 WoW가 실행 중일 때만 작동합니다.\n\n음악을 재생하고 WoW에서 /reload를 입력하세요.",
     "它位于通知区域（时钟旁边的图标）。它随 Windows 启动，只在 WoW 运行时工作。\n\n播放音乐，然后在 WoW 中输入 /reload。",
     "它位於通知區域（時鐘旁的圖示）。它隨 Windows 啟動，只在 WoW 執行時運作。\n\n播放音樂，然後在 WoW 中輸入 /reload。"],
    ["Remove the Azeradioth Helper?\n\nIt stops, no longer starts with Windows, and its files are deleted (including the exchange files in the addon folder). The addon itself stays installed; delete Interface\\AddOns\\Azeradioth to remove it too.",
     "Supprimer Azeradioth Helper ?\n\nIl s'arrête, ne démarre plus avec Windows et ses fichiers sont supprimés (y compris les fichiers d'échange dans le dossier de l'addon). L'addon reste installé ; supprime Interface\\AddOns\\Azeradioth pour l'enlever aussi.",
     "¿Eliminar Azeradioth Helper?\n\nSe detiene, deja de iniciarse con Windows y se borran sus archivos (también los de intercambio en la carpeta del addon). El addon sigue instalado; borra Interface\\AddOns\\Azeradioth para quitarlo también.",
     "Rimuovere Azeradioth Helper?\n\nSi chiude, non si avvia più con Windows e i suoi file vengono eliminati (anche i file di scambio nella cartella dell'addon). L'addon resta installato; elimina Interface\\AddOns\\Azeradioth per rimuovere anche quello.",
     "Remover o Azeradioth Helper?\n\nEle é encerrado, não inicia mais com o Windows e seus arquivos são apagados (inclusive os de troca na pasta do addon). O addon continua instalado; apague Interface\\AddOns\\Azeradioth para removê-lo também.",
     "Удалить Azeradioth Helper?\n\nОн остановится, больше не будет запускаться с Windows, а его файлы будут удалены (включая файлы обмена в папке аддона). Сам аддон останется; удалите Interface\\AddOns\\Azeradioth, чтобы убрать и его.",
     "Azeradioth Helper를 제거할까요?\n\n도우미가 종료되고 더 이상 Windows와 함께 시작되지 않으며 파일이 삭제됩니다(애드온 폴더의 교환 파일 포함). 애드온은 그대로 남습니다. 애드온도 지우려면 Interface\\AddOns\\Azeradioth를 삭제하세요.",
     "要移除 Azeradioth Helper 吗？\n\n它会停止运行，不再随 Windows 启动，其文件也会被删除（包括插件文件夹中的交换文件）。插件本身仍会保留；如需一并移除，请删除 Interface\\AddOns\\Azeradioth。",
     "要移除 Azeradioth Helper 嗎？\n\n它會停止執行，不再隨 Windows 啟動，其檔案也會被刪除（包括插件資料夾中的交換檔案）。插件本身仍會保留；如需一併移除，請刪除 Interface\\AddOns\\Azeradioth。"],
    ["It starts with Windows (an entry under Run in your user's registry) and checks GitHub for its own updates once a day; no personal data is sent. Both can be switched off in its tray menu.",
     "Il démarre avec Windows (une entrée Run dans le registre de ton compte) et vérifie une fois par jour sur GitHub s'il existe une mise à jour ; aucune donnée personnelle n'est envoyée. Les deux se désactivent dans son menu de la zone de notification.",
     "Se inicia con Windows (una entrada Run en el registro de tu usuario) y busca una vez al día sus propias actualizaciones en GitHub; no se envía ningún dato personal. Ambas cosas se pueden desactivar en su menú de la bandeja.",
     "Si avvia con Windows (una voce Run nel registro del tuo utente) e una volta al giorno cerca su GitHub i propri aggiornamenti; non viene inviato alcun dato personale. Entrambe le cose si possono disattivare nel suo menu dell'area di notifica.",
     "Ele inicia com o Windows (uma entrada Run no registro do seu usuário) e procura atualizações próprias no GitHub uma vez por dia; nenhum dado pessoal é enviado. As duas coisas podem ser desativadas no menu da bandeja.",
     "Он запускается вместе с Windows (запись Run в реестре вашего пользователя) и раз в день проверяет на GitHub свои обновления; личные данные не отправляются. И то и другое можно отключить в его меню в области уведомлений.",
     "Windows와 함께 시작되며(사용자 레지스트리의 Run 항목) 하루에 한 번 GitHub에서 자체 업데이트를 확인합니다. 개인 정보는 전송되지 않습니다. 둘 다 알림 영역 메뉴에서 끌 수 있습니다.",
     "它随 Windows 启动（在你的用户注册表 Run 下有一项），每天在 GitHub 上检查一次自身更新；不会发送任何个人数据。两者都可以在它的通知区域菜单中关闭。",
     "它隨 Windows 啟動（在你的使用者登錄 Run 下有一項），每天在 GitHub 上檢查一次自身更新；不會傳送任何個人資料。兩者都可以在它的通知區域選單中關閉。"],
];

#[cfg(test)]
mod tests {
    #[test]
    fn languages() {
        use super::*;
        assert_eq!(column(0x040c), Some(FR));
        assert_eq!(column(0x0804), Some(ZH_CN));
        assert_eq!(column(0x0404), Some(ZH_TW));
        assert_eq!(column(0x0407), None);
        assert_eq!(lookup(RU, "Quit"), Some("Выход"));
        assert_eq!(lookup(KO, "nope"), None);
    }
}
