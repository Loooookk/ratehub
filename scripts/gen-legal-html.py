#!/usr/bin/env python3
"""
将 docs/隐私政策模板.md 与 docs/用户协议模板.md 转换为可部署的静态 HTML 中文页面。

用法: python3 scripts/gen-legal-html.py
输出: docs/publish/privacy-policy.html
      docs/publish/user-agreement.html

说明: HTML 为自包含单文件（内联样式、无外部资源），UTF-8 编码，
      部署到任意静态服务器/云托管即可，审核要求：无需登录、无需跳转即可阅读。
"""
import re
import os
import html as html_mod

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TITLE = {'隐私政策模板': '汇率通 隐私政策', '用户协议模板': '汇率通 用户协议'}

TEMPLATE = """<!DOCTYPE html>
<html lang="zh-CN">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<meta name="description" content="{title}">
<title>{title}</title>
<style>
  * {{ box-sizing: border-box; }}
  body {{
    font-family: -apple-system, BlinkMacSystemFont, "PingFang SC", "Hiragino Sans GB",
      "Microsoft YaHei", "Noto Sans CJK SC", sans-serif;
    background: #f5f7fa; color: #1a1f2e; margin: 0; line-height: 1.85;
    -webkit-font-smoothing: antialiased;
  }}
  .page {{ max-width: 780px; margin: 0 auto; padding: 28px 16px 60px; }}
  .card {{
    background: #ffffff; border-radius: 16px; padding: 44px 40px;
    box-shadow: 0 2px 14px rgba(26, 31, 46, 0.06);
  }}
  @media (max-width: 600px) {{ .card {{ padding: 28px 20px; }} }}
  h1 {{ font-size: 24px; text-align: center; margin: 0 0 16px; color: #1a1f2e; }}
  h2 {{ font-size: 18px; margin: 30px 0 12px; padding-left: 10px;
       border-left: 4px solid #4c6ef5; color: #1a1f2e; }}
  h3 {{ font-size: 16px; margin: 20px 0 10px; color: #1a1f2e; }}
  .meta {{ text-align: center; color: #55607a; font-size: 13px; margin-bottom: 6px; }}
  blockquote {{
    margin: 14px 0; padding: 12px 16px; background: #f0f4ff;
    border-left: 3px solid #4c6ef5; color: #55607a; font-size: 13px;
    border-radius: 0 10px 10px 0; line-height: 1.7;
  }}
  blockquote p {{ margin: 4px 0; }}
  table {{ border-collapse: collapse; width: 100%; margin: 14px 0; font-size: 13px; }}
  th, td {{ border: 1px solid #e3e8f2; padding: 9px 12px; text-align: left; vertical-align: top; }}
  th {{ background: #f0f4ff; color: #1a1f2e; font-weight: 600; }}
  tr:nth-child(even) td {{ background: #fafbfe; }}
  a {{ color: #4c6ef5; text-decoration: none; word-break: break-all; }}
  a:hover {{ text-decoration: underline; }}
  ul, ol {{ padding-left: 26px; margin: 10px 0; }}
  li {{ margin: 4px 0; }}
  p {{ margin: 10px 0; font-size: 14.5px; }}
  strong {{ font-weight: 600; }}
  hr {{ border: none; border-top: 1px solid #eef1f6; margin: 24px 0; }}
  .footer {{ text-align: center; color: #8a93a6; font-size: 12px; margin-top: 22px; }}
</style>
</head>
<body>
<div class="page">
  <div class="card">
{body}
  </div>
  <p class="footer">© {year} 汇率通 · 开发者：解于洋</p>
</div>
</body>
</html>
"""


def inline(text: str) -> str:
    """处理行内元素：**加粗**、[文字](链接)"""
    text = html_mod.escape(text, quote=False)
    text = re.sub(r'\*\*(.+?)\*\*', r'<strong>\1</strong>', text)
    text = re.sub(r'\[(.+?)\]\((https?://[^)\s]+)\)', r'<a href="\1" target="_blank" rel="noopener">\2</a>', text)
    return text


def convert(md_path: str) -> str:
    title_key = next((k for k in TITLE if k in md_path), '隐私政策模板')
    title = TITLE[title_key]
    lines = open(md_path, encoding='utf-8').read().splitlines()

    out: list[str] = []
    i = 0
    n = len(lines)
    while i < n:
        line = lines[i]
        stripped = line.strip()

        # 空行
        if not stripped:
            i += 1
            continue
        # 分隔线
        if stripped == '---':
            out.append('<hr>')
            i += 1
            continue
        # 标题
        if stripped.startswith('### '):
            out.append(f'<h3>{inline(stripped[4:])}</h3>')
            i += 1
            continue
        if stripped.startswith('## '):
            out.append(f'<h2>{inline(stripped[3:])}</h2>')
            i += 1
            continue
        if stripped.startswith('# '):
            out.append(f'<h1>{inline(stripped[2:])}</h1>')
            i += 1
            continue
        # 引用块
        if stripped.startswith('>'):
            buf: list[str] = []
            while i < n and lines[i].strip().startswith('>'):
                buf.append(f'<p>{inline(lines[i].strip().lstrip(">").strip())}</p>')
                i += 1
            out.append('<blockquote>' + '\n'.join(buf) + '</blockquote>')
            continue
        # 表格
        if stripped.startswith('|'):
            rows: list[list[str]] = []
            while i < n and lines[i].strip().startswith('|'):
                cells = [c.strip() for c in lines[i].strip().strip('|').split('|')]
                rows.append(cells)
                i += 1
            if len(rows) >= 2:
                # 去掉 |---| 分隔行
                body_rows = [r for r in rows if not all(re.fullmatch(r':?-{2,}:?', c) for c in r)]
                html_rows: list[str] = []
                for ri, row in enumerate(body_rows):
                    tag = 'th' if ri == 0 else 'td'
                    html_rows.append('<tr>' + ''.join(f'<{tag}>{inline(c)}</{tag}>' for c in row) + '</tr>')
                out.append('<table>' + '\n'.join(html_rows) + '</table>')
            continue
        # 有序列表
        if re.match(r'^\d+\.\s', stripped):
            buf = []
            while i < n and re.match(r'^\d+\.\s', lines[i].strip()):
                item_text = re.sub(r'^\d+\.\s', '', lines[i].strip())
                buf.append(f'<li>{inline(item_text)}</li>')
                i += 1
            out.append('<ol>' + '\n'.join(buf) + '</ol>')
            continue
        # 无序列表
        if stripped.startswith('- '):
            buf = []
            while i < n and lines[i].strip().startswith('- '):
                buf.append(f'<li>{inline(lines[i].strip()[2:])}</li>')
                i += 1
            out.append('<ul>' + '\n'.join(buf) + '</ul>')
            continue
        # 普通段落
        out.append(f'<p>{inline(stripped)}</p>')
        i += 1

    return TEMPLATE.format(title=title, body='\n'.join(out), year='2026')


def main() -> None:
    publish_dir = os.path.join(ROOT, 'docs', 'publish')
    os.makedirs(publish_dir, exist_ok=True)
    jobs = [
        (os.path.join(ROOT, 'docs', '隐私政策模板.md'), os.path.join(publish_dir, 'privacy-policy.html')),
        (os.path.join(ROOT, 'docs', '用户协议模板.md'), os.path.join(publish_dir, 'user-agreement.html')),
    ]
    for md, html_path in jobs:
        content = convert(md)
        with open(html_path, 'w', encoding='utf-8') as f:
            f.write(content)
        print(f'生成: {os.path.relpath(html_path, ROOT)} ({len(content.encode("utf-8"))} bytes)')


if __name__ == '__main__':
    main()
