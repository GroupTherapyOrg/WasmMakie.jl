# Layout.jl: Shared sticky header, mobile drawer, main content container, and footer.

function docs_href(path::AbstractString)::String
    base = rstrip(get(ENV, "THERAPY_BASE", ""), '/')
    isempty(base) && return String(path)
    return path == "/" ? base * "/" : base * path
end

const _WM_BRAND_SVG = """<svg class="w-6 h-6 shrink-0" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" aria-hidden="true"><rect x="13" y="15" width="74" height="70" rx="14" fill="#FBF8F1" stroke="#211C16" stroke-width="5"/><path d="M28 30 L28 70 L72 70" fill="none" stroke="#211C16" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/><path d="M30 62 C41 61, 43 37, 54 37 C63 37, 65 50, 72 44" fill="none" stroke="#CB3C33" stroke-width="5.2" stroke-linecap="round"/><circle cx="54" cy="37" r="6.5" fill="#4063D8" stroke="#211C16" stroke-width="3.8"/></svg>"""

const _WM_GITHUB_SVG = """<svg class="w-[18px] h-[18px]" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="M12 0c-6.626 0-12 5.373-12 12 0 5.302 3.438 9.8 8.207 11.387.599.111.793-.261.793-.577v-2.234c-3.338.726-4.033-1.416-4.033-1.416-.546-1.387-1.333-1.756-1.333-1.756-1.089-.745.083-.729.083-.729 1.205.084 1.839 1.237 1.839 1.237 1.07 1.834 2.807 1.304 3.492.997.107-.775.418-1.305.762-1.604-2.665-.305-5.467-1.334-5.467-5.931 0-1.311.469-2.381 1.236-3.221-.124-.303-.535-1.524.117-3.176 0 0 1.008-.322 3.301 1.23.957-.266 1.983-.399 3.003-.404 1.02.005 2.047.138 3.006.404 2.291-1.552 3.297-1.23 3.297-1.23.653 1.653.242 2.874.118 3.176.77.84 1.235 1.911 1.235 3.221 0 4.609-2.807 5.624-5.479 5.921.43.372.823 1.102.823 2.222v3.293c0 .319.192.694.801.576 4.765-1.589 8.199-6.086 8.199-11.386 0-6.627-5.373-12-12-12z"/></svg>"""

const _WM_MENU_SVG = """<svg class="w-[18px] h-[18px]" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><line x1="4" y1="6" x2="20" y2="6"/><line x1="4" y1="12" x2="20" y2="12"/><line x1="4" y1="18" x2="20" y2="18"/></svg>"""

const _WM_NAV_ITEMS = [
    ("/getting-started/", "Getting Started"),
    ("/beautiful-makie/", "Beautiful Makie"),
    ("/signals/", "Signals"),
    ("/gallery/", "Gallery"),
    ("/stack/", "GroupTherapy Stack"),
]

function WasmMakieWordmark()
    return NavLink(
        docs_href("/"),
        RawHtml(
            _WM_BRAND_SVG *
                """<span>WasmMakie<span style="color:var(--jl-dot)">.</span><span style="color:var(--jl-j)">j</span><span style="color:var(--jl-l)">l</span></span>""",
        );
        class = "inline-flex items-center gap-2.5 text-[1.0625rem] font-semibold tracking-tight text-[var(--text)] hover:opacity-85 transition-opacity no-underline",
        active_class = "",
    )
end

function Layout(content)
    return Div(
        :class =>
            "min-h-screen flex flex-col bg-[var(--bg)] text-[var(--text)] transition-colors",
        Header(
            :class => "sticky top-0 z-40 h-16 wm-header",
            Div(
                :class =>
                    "max-w-6xl mx-auto h-full px-5 sm:px-8 flex items-center justify-between gap-4",
                WasmMakieWordmark(),
                Div(
                    :class => "flex items-center gap-1 sm:gap-2",
                    Nav(
                        Symbol("aria-label") => "Main navigation",
                        :class => "hidden md:flex items-center gap-1",
                        [
                            NavLink(
                                docs_href(path),
                                label;
                                class = "wm-nav-link",
                                active_class = "wm-nav-link-active",
                                inactive_class = "",
                            )
                            for (path, label) in _WM_NAV_ITEMS
                        ]...,
                    ),
                    Span(
                        Symbol("aria-hidden") => "true",
                        :class => "hidden lg:inline-block wm-nav-divider",
                    ),
                    A(
                        :href => "https://docs.makie.org/",
                        :target => "_blank",
                        :rel => "noopener noreferrer",
                        :class => "hidden lg:inline-flex wm-nav-ext-pill mr-1",
                        Span("Makie Docs"),
                        Span(
                            :class => "wm-nav-ext-arrow",
                            Symbol("aria-hidden") => "true",
                            "↗",
                        ),
                    ),
                    A(
                        :href => "https://github.com/GroupTherapyOrg/WasmMakie.jl",
                        :target => "_blank",
                        :rel => "noopener noreferrer",
                        Symbol("aria-label") => "WasmMakie.jl on GitHub",
                        :class => "wm-icon-btn",
                        RawHtml(_WM_GITHUB_SVG),
                    ),
                    DarkModeToggle(),
                    Details(
                        Symbol("data-mobile-nav") => "",
                        :class => "relative md:hidden",
                        Summary(
                            Symbol("aria-label") => "Open navigation menu",
                            :class => "wm-icon-btn cursor-pointer",
                            RawHtml(_WM_MENU_SVG),
                        ),
                        Div(
                            :class =>
                                "absolute right-0 mt-2 w-56 p-2 wm-card flex flex-col gap-1 z-50",
                            [
                                NavLink(
                                    docs_href(path),
                                    label;
                                    class = "wm-nav-link w-full justify-start",
                                    active_class = "wm-nav-link-active",
                                    inactive_class = "",
                                )
                                for (path, label) in _WM_NAV_ITEMS
                            ]...,
                            Div(:class => "my-1 border-t border-[var(--hairline)]"),
                            A(
                                :href => "https://docs.makie.org/",
                                :target => "_blank",
                                :rel => "noopener noreferrer",
                                :class => "wm-nav-ext-pill w-full justify-between",
                                Span("Makie Docs"),
                                Span(
                                    :class => "wm-nav-ext-arrow",
                                    Symbol("aria-hidden") => "true",
                                    "↗",
                                ),
                            ),
                        ),
                    ),
                ),
            ),
        ),
        MainEl(
            :id => "page-content",
            :class => "flex-1 w-full max-w-6xl mx-auto px-5 sm:px-8 pt-10 pb-14",
            content,
        ),
        Footer(
            :class => "border-t border-[var(--hairline)] mt-12",
            Div(
                :class =>
                    "max-w-6xl mx-auto px-5 sm:px-8 py-8 flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4 text-sm text-[var(--text-3)]",
                A(
                    :href => "https://github.com/GroupTherapyOrg",
                    :target => "_blank",
                    :rel => "noopener noreferrer",
                    :class =>
                        "no-underline hover:text-[var(--text)] transition-colors font-medium",
                    "GroupTherapyOrg",
                ),
                Div(
                    :class => "flex flex-wrap items-center gap-5",
                    A(
                        :href => "https://docs.makie.org/",
                        :target => "_blank",
                        :rel => "noopener noreferrer",
                        :class => "no-underline hover:text-[var(--text)] transition-colors",
                        "Makie Docs",
                    ),
                    A(
                        :href => "https://github.com/GroupTherapyOrg/WasmTarget.jl",
                        :target => "_blank",
                        :rel => "noopener noreferrer",
                        :class => "no-underline hover:text-[var(--text)] transition-colors",
                        "WasmTarget.jl",
                    ),
                    A(
                        :href => "https://github.com/GroupTherapyOrg/Therapy.jl",
                        :target => "_blank",
                        :rel => "noopener noreferrer",
                        :class => "no-underline hover:text-[var(--text)] transition-colors",
                        "Therapy.jl",
                    ),
                    A(
                        :href => "https://github.com/GroupTherapyOrg/Snapshot.jl",
                        :target => "_blank",
                        :rel => "noopener noreferrer",
                        :class => "no-underline hover:text-[var(--text)] transition-colors",
                        "Snapshot.jl",
                    ),
                ),
                P(
                    :class => "m-0",
                    "Built with ",
                    RawHtml(
                        """<span class="font-medium text-[var(--text)]">Therapy<span style="color:var(--jl-dot)">.</span><span style="color:var(--jl-j)">j</span><span style="color:var(--jl-l)">l</span></span>""",
                    ),
                    " + ",
                    RawHtml(
                        """<span class="font-medium text-[var(--text)]">WasmMakie<span style="color:var(--jl-dot)">.</span><span style="color:var(--jl-j)">j</span><span style="color:var(--jl-l)">l</span></span>""",
                    ),
                ),
            ),
        ),
        RawHtml(
            """<script>(function(){
document.addEventListener('click',function(e){
  var menu=document.querySelector('[data-mobile-nav]');
  if(menu&&menu.open&&(!menu.contains(e.target)||e.target.closest('[data-mobile-nav] a')))menu.removeAttribute('open');
  var fbtn=e.target.closest('#wm-gallery-filters [data-filter-cat]');
  if(fbtn){
    var bar=document.getElementById('wm-gallery-filters');
    var cat=fbtn.getAttribute('data-filter-cat');
    if(bar){bar.querySelectorAll('[data-filter-cat]').forEach(function(b){b.setAttribute('data-active',b===fbtn?'true':'false');});}
    document.querySelectorAll('[data-gallery-section]').forEach(function(sec){
      var sc=sec.getAttribute('data-gallery-section');
      if(cat==='all'){sec.style.display='';return;}
      if(sc==='grid'){sec.style.display=(cat==='starters')?'none':'';}
      else{sec.style.display=(sc===cat)?'':'none';}
    });
    var grid=document.getElementById('wm-recipe-grid');
    if(grid){
      grid.querySelectorAll('[data-gallery-card]').forEach(function(card){
        var cc=card.getAttribute('data-gallery-cat');
        card.style.display=(cat==='all'||cc===cat)?'':'none';
      });
    }
  }
});
document.addEventListener('keydown',function(e){var menu=document.querySelector('[data-mobile-nav]');if(e.key==='Escape'&&menu&&menu.open){menu.removeAttribute('open');var s=menu.querySelector('summary');if(s)s.focus();}});
function bindOrbit3D(){
  document.querySelectorAll('[data-orbit3d]').forEach(function(root){
    if(root.dataset.orbitBound==='1')return;
    var canvas=root.querySelector('canvas');
    var azEl=root.querySelector('[data-orbit-az]');
    var elEl=root.querySelector('[data-orbit-el]');
    var zmEl=root.querySelector('[data-orbit-zoom]');
    if(!canvas||!azEl||!elEl)return;
    root.dataset.orbitBound='1';
    var drag=null, rafPending=0, pendingAz=null, pendingEl=null;
    function flushDrag(){
      rafPending=0;
      if(pendingAz!==null&&pendingAz!==azEl.value){azEl.value=pendingAz;azEl.dispatchEvent(new Event('input',{bubbles:true}));}
      if(pendingEl!==null&&pendingEl!==elEl.value){elEl.value=pendingEl;elEl.dispatchEvent(new Event('input',{bubbles:true}));}
    }
    canvas.addEventListener('pointerdown',function(e){
      if(e.button!==0&&e.pointerType==='mouse')return;
      if(canvas.setPointerCapture)try{canvas.setPointerCapture(e.pointerId);}catch(_){}
      drag={id:e.pointerId,x:e.clientX,y:e.clientY,az:Number(azEl.value)||0,el:Number(elEl.value)||22};
    });
    canvas.addEventListener('pointermove',function(e){
      if(!drag||e.pointerId!==drag.id)return;
      var dx=e.clientX-drag.x;
      var dy=e.clientY-drag.y;
      var naz=Math.round((drag.az-dx*0.65)%360);
      if(naz<0)naz+=360;
      var nel=Math.max(-80,Math.min(80,Math.round(drag.el+dy*0.55)));
      pendingAz=String(naz);
      pendingEl=String(nel);
      if(!rafPending){rafPending=requestAnimationFrame(flushDrag);}
    });
    function endDrag(e){if(drag&&e.pointerId===drag.id){if(rafPending){cancelAnimationFrame(rafPending);flushDrag();}drag=null;}}
    canvas.addEventListener('pointerup',endDrag);
    canvas.addEventListener('pointercancel',endDrag);
    if(zmEl){
      canvas.addEventListener('wheel',function(e){
        e.preventDefault();
        var cur=Number(zmEl.value)||100;
        var next=Math.max(Number(zmEl.min)||60,Math.min(Number(zmEl.max)||160,Math.round(cur+(e.deltaY>0?-8:8))));
        if(String(next)!==zmEl.value){zmEl.value=String(next);zmEl.dispatchEvent(new Event('input',{bubbles:true}));}
      },{passive:false});
    }
    var resetBtn=root.querySelector('[data-orbit-reset]');
    if(resetBtn){
      resetBtn.addEventListener('click',function(){
        [azEl,elEl,zmEl].forEach(function(inp){
          if(!inp)return;
          var def=inp.getAttribute('data-default');
          if(def!==null){inp.value=def;inp.dispatchEvent(new Event('input',{bubbles:true}));}
        });
      });
    }
  });
}
if(document.readyState==='loading'){document.addEventListener('DOMContentLoaded',bindOrbit3D);}else{bindOrbit3D();}
new MutationObserver(bindOrbit3D).observe(document.documentElement,{childList:true,subtree:true});
})();</script>""",
        ),
    )
end
