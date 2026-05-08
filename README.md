# 🎵 MusiTag — 音乐管理 + 播放 + 自动刮削

**音流 + music-tag-web 的融合体。**

## 核心理念

> "把下载好的歌曲扔进去，自动刮削，直接播放。"

### 痛点解决
- 音流（StreamMusic）只是播放器，**没有自动刮削**能力
- music-tag-web 能刮削和编辑标签，但**没有全平台播放器体验**
- MusiTag = 自动刮削 + 智能标签管理 + 全平台播放

## 技术架构

```
┌─────────────────────────────────────────────────────┐
│                  Flutter App (全平台)                  │
│  ┌─────────────┐  ┌──────────────┐  ┌─────────────┐  │
│  │   播放器     │  │  刮削管理     │  │  标签编辑    │  │
│  │  (播放控制)  │  │ (自动/手动)   │  │  (批量/单个) │  │
│  └──────┬──────┘  └──────┬───────┘  └──────┬──────┘  │
│         └────────────────┼─────────────────┘          │
│                    Subsonic API                       │
└──────────────────────────┼────────────────────────────┘
                           │
┌──────────────────────────┼────────────────────────────┐
│                 Python Backend (FastAPI)               │
│  ┌──────────────┐  ┌──────────┐  ┌──────────────────┐ │
│  │  Subsonic API │  │ 刮削引擎  │  │ 标签编辑引擎      │ │
│  │ (兼容所有客户端)│  │(网易云/咪咕)│  │ (mutagen/music-tag)│
│  └──────┬───────┘  └────┬─────┘  └────────┬─────────┘ │
│         │               │                  │           │
│         └───────────────┼──────────────────┘           │
│                    ┌────┴────┐                         │
│                    │ 音乐文件  │                         │
│                    │ (本地/NAS) │                        │
│                    └─────────┘                         │
└────────────────────────────────────────────────────────┘
```

## 功能规划

### v0.1 MVP
- [x] Subsonic API 兼容（可被音流/Musiver 等客户端连接）
- [x] 文件夹监控 + 自动扫描
- [x] 网易云音乐刮削（封面、标签、歌词）
- [x] 咪咕音乐刮削（备用源）
- [x] 基础 Web 管理界面

### v0.2 播放器 + 完整编辑
- [ ] Flutter 客户端 (Android/iOS/Windows/macOS/Linux)
- [ ] 内置播放器（基于 libmpv / flutter_audio_service）
- [ ] 标签批量编辑界面
- [ ] 专辑/艺术家管理
- [ ] 歌词显示

### v0.3 进阶
- [ ] Jellyfin/Emby 兼容
- [ ] 智能刮削匹配（MusicBrainz）
- [ ] 播放列表管理
- [ ] 多用户支持
- [ ] Docker 一键部署

## 快速开始

### 后端
```bash
cd server
pip install -r requirements.txt
python main.py
```

### 客户端
```bash
cd client
flutter pub get
flutter run
```

## 目录结构

```
musitag/
├── README.md
├── server/              # Python FastAPI 后端
│   ├── main.py          # 入口
│   ├── config.py        # 配置
│   ├── database.py      # 数据库 (SQLite/MySQL)
│   ├── models.py        # 数据模型
│   ├── subsonic/        # Subsonic API 兼容层
│   ├── scraper/         # 刮削引擎
│   │   ├── netease.py   # 网易云音乐
│   │   ├── migu.py      # 咪咕音乐
│   │   └── base.py      # 基类
│   ├── tag_editor/      # 标签编辑 (mutagen)
│   ├── scanner/         # 文件扫描监控
│   └── requirements.txt
├── client/              # Flutter 客户端 (TODO)
└── docker-compose.yml   # 一键部署
```
