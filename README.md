# 听读 · 中英双语逐句对照

一个免费、免登录的中英双语听读网站：把一段中英文字粘进来（或导入 TXT / DOCX / PDF / 拍照 OCR），自动切成逐句对照，点句朗读、点词查义、记录学习进度。所有数据只存在你自己的浏览器里，不上传服务器。

- 线上地址：<https://ahzsbyy.pages.dev/>
- 反馈邮箱：348250371@qq.com
- 技术栈：单文件 HTML + 原生 JS + Cloudflare Pages Functions（翻译代理 / 语音代理），无构建步骤、无框架、无数据库服务端。

## 功能

**首页（学习工作台）**
- 问候语 + 今日日期，一键导入
- 5 个真实统计：今日学习时长、今日朗读句数、今日新词、累计学习、连续打卡
- 继续上次学习（带真实进度条，可"继续听读"或"从头开始"）
- 最近阅读列表、4 个快捷入口（文件导入 / 图片识别 / 我的词汇本 / 中英互译）

**听读**
- 逐句中英对照，点句子朗读，播放/暂停、上一句/下一句、语速、重复、循环、中/英/双语模式
- 点击英文单词弹出释义（走 `/translate` 代理，谷歌优先、MyMemory 兜底），可朗读、可加入词汇本
- 自动记录每篇文章的阅读进度，刷新、关掉浏览器再回来都能接着读
- 文章库：所有读过的文章都在里面，可切换、可删除，各自独立记住进度

**导入**
- 粘贴文本、上传 TXT / DOCX / PDF、拍照或选图 OCR
- 自动配对中英句子；只有中文时自动翻成英文，只有英文时自动翻成中文
- 导入进度条（PDF 逐页解析时有真实进度）

**词汇本 / 句子收藏**
- 多本词汇本，可新建、重命名、删除，词条增删改
- 词汇本内可直接拍照、传图、传文件、粘贴导入
- **抽认卡复习**：随机抽词，先想再看释义，标"记住了 / 再来一次"，一轮结束给结果，认识满两次记为"已掌握"
- **选择题测试**：给英文选中文，答错自动重排到本轮末尾再考一次
- 句子收藏：把喜欢的对照句存下来

**每日目标**
- 在"我的 → 每日朗读目标"里设每天想读完多少句（0 表示不设）
- 首页目标条显示"已完成 / 目标"，读完自动满格

**其他**
- 深色模式（跟随手动开关，刷新后保留）
- 一键导出全部数据为 JSON，可从备份合并恢复
- 手机端底部导航（首页 / 文章 / 词汇本 / 我的）

## 目录结构

```
index.html            页面源码（样式、脚本全部内联，改完直接部署）
dist/index.html       部署副本（wrangler 上传这个目录）
functions/
  translate.js        /translate 翻译代理（谷歌 gtx → MyMemory 兜底，带短重试）
  tts.js              /tts 语音代理（部分环境 speechSynthesis 不可用时的兜底）
docs/交付说明.md       验收清单、数据迁移说明、已知问题与后续建议
wrangler.toml         Cloudflare Pages 配置
```

## 本地预览

```powershell
cd D:\听读
python -m http.server 8901 --directory dist
# 打开 http://localhost:8901
```

> 本地没有 Cloudflare Functions，`/translate`、`/tts` 会 404，属正常现象；查词、TTS 兜底需要部署后才能用。

## 部署（Cloudflare Pages）

```powershell
cd D:\听读
Copy-Item index.html dist\index.html -Force
npx -y wrangler pages deploy dist --project-name ahzsbyy            # 生产
npx -y wrangler pages deploy dist --project-name ahzsbyy --branch preview  # 预览分支，不影响生产
```

## 数据存放

数据全部在浏览器本地，换设备、换浏览器、清缓存都不会跟着走（所以要备份就用"我的 → 导出全部数据"）。

| 位置 | 键 / 库 | 内容 |
| --- | --- | --- |
| IndexedDB | `tingdu2` / `articles` | 文章记录：标题、原文、进度、总句数、是否读完 |
| IndexedDB | `tingdu2` / `kv` | 迁移备份、迁移标记、学习统计、查词缓存 |
| localStorage | `tingdu.content.v1` | 当前文章原文（旧版兼容镜像） |
| localStorage | `tingdu.prefs.v1` | 语速、音色、阅读模式、重复/循环、上次打开的文章 |
| localStorage | `tingdu.library.v1` | 句子收藏 |
| localStorage | `tingdu.notebooks.v1` | 词汇本 |
| localStorage | `tingdu.theme.v1` | 深浅色 |

旧版四个 key 一律保留、不清空；新版首次打开会自动把旧文章搬进 IndexedDB，搬之前先原样备份到 `kv['legacy.backup.v1']`。

## 浏览器支持

Chrome / Edge / Safari / 微信内置浏览器均可。语音朗读依赖系统的 `speechSynthesis`，个别机型需要先点一下页面再播放；iOS 需允许声音播放。

## 许可

个人免费项目，代码可自行取用修改，转载注明出处即可。

