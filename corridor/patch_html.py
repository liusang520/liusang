#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""把 tsf-mirror-corridor.html 改造成适合 iPad 全屏游玩的版本：
1) canvas 3x 超采样（960x540 -> 2880x1620，绘制坐标不变），Retina 下不糊
2) 画布保持 16:9 在屏幕中居中，去掉 1280px 宽度上限，背景铺满整屏
3) 虚拟按键从画面里搬到底部黑边，放大到好按的尺寸，不再挡游戏内容
4) 手记面板支持点空白处关闭（原来只能按键盘 H / Esc）
5) 屏蔽 iOS 双指缩放、长按菜单、页面滚动
用法: python3 patch_html.py 输入.html 输出.html
"""
import re
import sys

SRC, DST = sys.argv[1], sys.argv[2]
html = open(SRC, encoding="utf-8").read()

def sub1(pattern, repl, flags=0):
    global html
    new, n = re.subn(pattern, repl, html, count=1, flags=flags)
    if n != 1:
        raise SystemExit("补丁失败，找不到: %s" % pattern[:60])
    html = new

# 1) viewport 支持刘海/安全区
sub1(r'<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no">',
     '<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no,viewport-fit=cover">')

# 2) canvas 3x 超采样
sub1(r'<canvas id="cv" width="960" height="540"></canvas>',
     '<canvas id="cv" width="2880" height="1620"></canvas>')
sub1(r"const cv=document\.getElementById\('cv'\), ctx=cv\.getContext\('2d'\), W=960, H=540;",
     "const cv=document.getElementById('cv'), ctx=cv.getContext('2d'), W=960, H=540;\n"
     "  ctx.scale(3,3); // 3x 超采样：内部仍按 960x540 逻辑坐标绘制")

# 3) 删掉原来的 pointer:coarse 规则（下面统一接管虚拟按键）
sub1(r'  @media \(pointer:coarse\)\{#touch\{display:block\}[^\n]*\n',
     '')

# 4) 布局补丁（追加到 </style> 之前）
CSS = r"""
  /* ================= iPad / iOS 全屏适配补丁 ================= */
  html,body{overscroll-behavior:none;-webkit-touch-callout:none}
  #stage{position:fixed;inset:0;width:100%;height:100%;
    background:radial-gradient(ellipse at 50% 42%,#242a58 0%,#111430 52%,#05060f 100%)}
  /* 画布保持 16:9，铺满可用区域居中，不再被 1280px 卡住 */
  #wrap{width:min(100vw,calc(100vh * 16 / 9));height:min(56.25vw,100vh);
    max-width:none;max-height:none;aspect-ratio:16/9}
  canvas{border-radius:6px;box-shadow:0 18px 60px rgba(0,0,0,.55),0 0 0 1px rgba(160,180,255,.16)}
  /* 顶部工具栏、提示浮层搬到画布上方的黑边里，不再压住游戏 HUD */
  #tools{position:fixed;top:max(10px,env(safe-area-inset-top));left:max(14px,env(safe-area-inset-left));z-index:14}
  #notePop{position:fixed;top:max(10px,env(safe-area-inset-top));right:max(14px,env(safe-area-inset-right));width:min(320px,42%)}
  /* 虚拟按键：放到画面外的底部黑边，横向均分，尺寸随屏高放大 */
  #touch.touch{display:flex;position:fixed;left:0;right:0;bottom:0;top:auto;height:auto;
    justify-content:space-between;align-items:flex-end;gap:12px;z-index:13;pointer-events:none;
    padding:0 max(18px,3.2vw) calc(env(safe-area-inset-bottom,0px) + 10px)}
  #touch.touch .tbtn{position:relative!important;left:auto!important;right:auto!important;
    top:auto!important;bottom:auto!important;
    width:clamp(60px,8.6vh,88px);height:clamp(60px,8.6vh,88px);
    font-size:clamp(20px,2.7vh,27px);border-radius:50%;
    background:rgba(255,255,255,.13);border:1px solid rgba(188,200,255,.34);
    box-shadow:0 8px 22px rgba(0,0,0,.42);backdrop-filter:blur(6px)}
  #touch.touch .tbtn:active{background:rgba(255,217,138,.32);border-color:rgba(255,217,138,.7)}
  #touch.touch #tSwap{font-size:clamp(12px,1.65vh,16px);letter-spacing:.02em}
  /* 手记最后一行的提示改成触屏说法 */
  #journalCard .hint:after{content:""}
"""

sub1(r'</style>', CSS + '</style>')

# 5) 手记：点空白处关闭
sub1(r"\$\('journalBtn'\)\.onclick=\(\)=>toggleJournal\(\);",
     "$('journalBtn').onclick=()=>toggleJournal();\n"
     "  $('journal').onclick=e=>{if(e.target===$('journal'))toggleJournal(false);};")

# 6) 触屏文案
sub1(r'<div class="hint">按 H / Esc 合上手记</div>',
     '<div class="hint">点空白处合上手记</div>')

# 6b) 键位提示改成触屏说法
sub1(r"'A / D 移动，空格跳跃'", "'点 ◀ ▶ 移动，点「跳」起跳'")
sub1(r"'靠近月纹：Tab 换身，E 唤醒'", "'月纹旁：点「切换」换身，点 E 唤醒'")
sub1(r"fillText\('Tab 换身 · H 手记'", "fillText('切换 换身 · 手记'")
sub1(r"'按 空格 / 点击按钮开始'", "'点 推 开 镜 门 开始'")
sub1(r'<div class="hint">按 空格 / E / 点击 继续</div>',
     '<div class="hint">点一下屏幕 继续</div>')
sub1(r'<span class="key"><b>← → / A D</b> 移动</span><span class="key"><b>空格 / W</b> 跳跃</span>\s*'
     r'<span class="key"><b>Tab / Q</b> 换身</span><span class="key"><b>E / J</b> 触碰机关</span>\s*'
     r'<span class="key"><b>H</b> 换身手记</span><span class="key"><b>R</b> 重开本关</span>',
     '<span class="key"><b>◀ ▶</b> 移动</span><span class="key"><b>跳</b> 起跳 / 二段跳</span>\n'
     '          <span class="key"><b>切换</b> 换身</span><span class="key"><b>E</b> 触碰机关</span>\n'
     '          <span class="key"><b>✎ 手记</b> 换身手记</span>')

# 7) 末尾追加 iOS 手势防护 + 自动开启虚拟按键
TAIL = r"""
<script>
/* ===== iPad 打包补充 ===== */
(function(){
  if (navigator.maxTouchPoints > 0) {
    var t = document.getElementById('touch');
    if (t) t.classList.add('touch');
  }
  ['gesturestart','gesturechange','gestureend'].forEach(function(n){
    document.addEventListener(n, function(e){ e.preventDefault(); }, {passive:false});
  });
  document.addEventListener('contextmenu', function(e){ e.preventDefault(); });
  document.addEventListener('touchmove', function(e){
    var inList = e.target && e.target.closest && e.target.closest('#entries');
    if (!inList) e.preventDefault();
  }, {passive:false});
  document.addEventListener('dblclick', function(e){ e.preventDefault(); });
  var meta = document.querySelector('meta[name=viewport]');
  if (meta) meta.setAttribute('content','width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no,viewport-fit=cover');
})();
</script>
"""
sub1(r'</body>', TAIL + '</body>')

open(DST, "w", encoding="utf-8").write(html)
print("OK ->", DST, len(html), "bytes")
