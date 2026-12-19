" weaselwords.vim - highlight weasel words, passive voice and E-Prime
" Maintainer: mo42
" License:    MIT (see LICENSE)

scriptencoding utf-8

let s:save_cpo = &cpoptions
set cpoptions&vim

" ---------------------------------------------------------------------------
" Word lists
" ---------------------------------------------------------------------------

function! s:Dir(kind) abort
  return a:kind ==# 'words' ? 'weaselwords/' : 'weaselwords/' . a:kind . '/'
endfunction

" All languages with a list of a:kind ('words', 'passive' or 'eprime')
" somewhere in 'runtimepath'.
function! weaselwords#Languages(kind) abort
  let l:files = globpath(&runtimepath, s:Dir(a:kind) . '*.txt', 0, 1)
  return uniq(sort(map(l:files, 'fnamemodify(v:val, ":t:r")')))
endfunction

" Map a language name as found in 'spelllang' to an available list:
" 'en_us' -> 'en_us', 'EN_US' -> 'en_us', 'en' -> 'en_us', 'de_20' -> 'de_de'.
function! s:Resolve(kind, lang) abort
  let l:lang = tolower(a:lang)
  let l:available = weaselwords#Languages(a:kind)
  if index(l:available, l:lang) >= 0
    return l:lang
  endif
  let l:prefix = matchstr(l:lang, '^\a\+')
  if empty(l:prefix)
    return ''
  endif
  for l:candidate in l:available
    if l:candidate ==# l:prefix || stridx(l:candidate, l:prefix . '_') == 0
      return l:candidate
    endif
  endfor
  return ''
endfunction

" Resolve a comma or space separated list of languages; unknown ones are
" dropped.
function! s:ResolveAll(kind, langs) abort
  let l:result = []
  for l:lang in split(a:langs, '[, ]\+')
    let l:resolved = s:Resolve(a:kind, l:lang)
    if !empty(l:resolved) && index(l:result, l:resolved) < 0
      call add(l:result, l:resolved)
    endif
  endfor
  return l:result
endfunction

function! s:Strip(line) abort
  return substitute(a:line, '^\s\+\|\s\+$', '', 'g')
endfunction

" Read the lines of every list of a:kind for a:langs. A list may exist in
" several 'runtimepath' directories (e.g. the plugin and ~/.vim); all of them
" are merged. Empty lines and lines starting with '#' are skipped.
function! s:ReadLists(kind, langs) abort
  let l:lines = []
  for l:lang in a:langs
    for l:file in globpath(&runtimepath, s:Dir(a:kind) . l:lang . '.txt', 0, 1)
      call add(l:lines, filter(readfile(l:file), 'v:val !~# ''^\s*\%(#.*\)\=$'''))
    endfor
  endfor
  return l:lines
endfunction

" ---------------------------------------------------------------------------
" Patterns
" ---------------------------------------------------------------------------

" Turn one word list entry into a literal ('\V') pattern.
"
" Entries match at the start of a word and include inflected forms
" ('detail' also matches 'detailed'). A trailing space, or a:whole_word,
" restricts the entry to whole words. Whitespace inside a phrase matches any
" whitespace, including line breaks, and an apostrophe also matches the
" typographic one.
function! s:EntryPattern(entry, whole_word) abort
  let l:whole = a:whole_word || a:entry =~# '\s$'
  let l:word = s:Strip(a:entry)
  if empty(l:word)
    return ''
  endif
  let l:pat = escape(l:word, '\')
  let l:pat = substitute(l:pat, '\s\+', '\\_s\\+', 'g')
  let l:pat = substitute(l:pat, "['’]", "\\\\['’]", 'g')
  if l:word =~# '^\k'
    let l:pat = '\<' . l:pat
  endif
  if l:whole && l:word =~# '\k$'
    let l:pat .= '\>'
  endif
  return l:pat
endfunction

function! s:ByLengthDesc(a, b) abort
  return strlen(a:b) - strlen(a:a)
endfunction

" One pattern per entry of the a:kind ('words' or 'eprime') lists for
" a:langs, longest first.
" Lines starting with '!' remove an entry, so a personal list can switch off
" words of the bundled one.
"
" Separate patterns are several times faster to match than a single
" alternation of all entries, and overlapping highlights simply merge.
function! s:WordPatterns(kind, langs, whole_word) abort
  let l:entries = {}
  let l:excluded = {}
  for l:list in s:ReadLists(a:kind, a:langs)
    for l:line in l:list
      if l:line =~# '^!'
        let l:excluded[tolower(s:Strip(l:line[1:]))] = 1
      else
        let l:entries[l:line] = 1
      endif
    endfor
  endfor
  let l:patterns = []
  for l:entry in keys(l:entries)
    if !has_key(l:excluded, tolower(s:Strip(l:entry)))
      call add(l:patterns, s:EntryPattern(l:entry, a:whole_word))
    endif
  endfor
  call filter(l:patterns, '!empty(v:val)')
  " Longest first, so :WeaselWordsRemove deletes 'due to the fact that'
  " before 'due to' can break it up.
  call sort(uniq(sort(l:patterns)), 's:ByLengthDesc')
  return map(l:patterns, '''\c\V'' . v:val')
endfunction

" Passive lists are 'very magic' regexes: auxiliary verbs, a line '--', then
" participles. Both sections of all lists for a:langs are merged.
function! s:PassivePattern(langs) abort
  let l:auxiliaries = []
  let l:participles = []
  for l:list in s:ReadLists('passive', a:langs)
    let l:sep = index(l:list, '--')
    if l:sep < 0
      continue
    endif
    call extend(l:auxiliaries, l:sep > 0 ? l:list[: l:sep - 1] : [])
    call extend(l:participles, l:list[l:sep + 1 :])
  endfor
  call map(l:auxiliaries, 's:Strip(v:val)')
  call map(l:participles, 's:Strip(v:val)')
  if empty(l:auxiliaries) || empty(l:participles)
    return ''
  endif
  return '\c\v<(' . join(uniq(sort(l:auxiliaries)), '|') . ')>\_s+('
        \ . join(uniq(sort(l:participles)), '|') . ')>'
endfunction

" ---------------------------------------------------------------------------
" Per-buffer state, applied to windows as match highlights
" ---------------------------------------------------------------------------
"
" b:weaselwords          {'words': [..], 'passive': [..], 'eprime': [..]}
" b:weaselwords_patterns [[highlight group, pattern], ...] for the buffer
" w:weaselwords_ids      match ids added to the window
" w:weaselwords_applied  the patterns those ids belong to
"
" Matches belong to windows, not buffers, so they are synced whenever a
" buffer is shown in a window (see plugin/weaselwords.vim).

function! s:Empty() abort
  return {'words': [], 'passive': [], 'eprime': []}
endfunction

function! s:Build() abort
  let l:state = get(b:, 'weaselwords', s:Empty())
  let l:patterns = []
  if !empty(l:state.words)
    for l:pat in s:WordPatterns('words', l:state.words, 0)
      call add(l:patterns, ['WeaselWord', l:pat])
    endfor
  endif
  if !empty(l:state.passive)
    let l:pat = s:PassivePattern(l:state.passive)
    if !empty(l:pat)
      call add(l:patterns, ['WeaselPassive', l:pat])
    endif
  endif
  " Added last, so with equal priority it shows on top of a weasel word.
  for l:pat in s:WordPatterns('eprime', get(l:state, 'eprime', []), 1)
    call add(l:patterns, ['WeaselEPrime', l:pat])
  endfor
  if empty(l:patterns)
    unlet! b:weaselwords b:weaselwords_patterns
  else
    let b:weaselwords = l:state
    let b:weaselwords_patterns = l:patterns
  endif
  call s:SyncAllWindows()
endfunction

" Make the matches of the current window agree with its buffer.
function! weaselwords#Sync() abort
  let l:want = get(b:, 'weaselwords_patterns', [])
  let l:ids = get(w:, 'weaselwords_ids', [])
  let l:present = map(getmatches(), 'v:val.id')
  let l:intact = empty(filter(copy(l:ids), 'index(l:present, v:val) < 0'))
  if l:intact && get(w:, 'weaselwords_applied', []) ==# l:want
    return
  endif
  for l:id in l:ids
    silent! call matchdelete(l:id)
  endfor
  unlet! w:weaselwords_ids w:weaselwords_applied
  if empty(l:want)
    return
  endif
  let l:priority = get(g:, 'weaselwords_priority', -1)
  let w:weaselwords_ids = []
  for [l:group, l:pat] in l:want
    call add(w:weaselwords_ids, matchadd(l:group, l:pat, l:priority))
  endfor
  let w:weaselwords_applied = deepcopy(l:want)
endfunction

function! s:SyncAllWindows() abort
  if exists('*win_findbuf') && exists('*win_execute')
    for l:winid in win_findbuf(bufnr('%'))
      call win_execute(l:winid, 'call weaselwords#Sync()')
    endfor
  endif
  call weaselwords#Sync()
endfunction

function! s:Warn(msg) abort
  echohl WarningMsg
  echomsg 'weaselwords: ' . a:msg
  echohl None
endfunction

function! s:LangsOrSpelllang(langs) abort
  return empty(a:langs) ? &l:spelllang : a:langs
endfunction

" ---------------------------------------------------------------------------
" Public API
" ---------------------------------------------------------------------------

" Highlight weasel words, passive voice (unless g:weaselwords_passive is 0)
" and E-Prime violations (if g:weaselwords_eprime is 1) in the current
" buffer. a:langs is a comma separated list of languages; empty means
" 'spelllang'. With a:1 set, do not warn about missing lists.
function! weaselwords#Enable(langs, ...) abort
  let l:quiet = get(a:000, 0, 0)
  let l:langs = s:LangsOrSpelllang(a:langs)
  let l:words = s:ResolveAll('words', l:langs)
  let l:passive = get(g:, 'weaselwords_passive', 1)
        \ ? s:ResolveAll('passive', l:langs) : []
  let l:eprime = get(g:, 'weaselwords_eprime', 0)
        \ ? s:ResolveAll('eprime', l:langs) : []
  if empty(l:words) && empty(l:passive) && empty(l:eprime)
    if !l:quiet
      call s:Warn('no word list for "' . l:langs . '"; available: '
            \ . join(weaselwords#Languages('words'), ', '))
    endif
    return 0
  endif
  let b:weaselwords = {'words': l:words, 'passive': l:passive, 'eprime': l:eprime}
  call s:Build()
  return 1
endfunction

function! weaselwords#Disable() abort
  unlet! b:weaselwords
  call s:Build()
endfunction

function! weaselwords#Toggle(langs) abort
  if exists('b:weaselwords')
    call weaselwords#Disable()
    echo 'weaselwords: off'
  elseif weaselwords#Enable(a:langs)
    echo 'weaselwords: ' . join(b:weaselwords.words + b:weaselwords.eprime, ', ')
  endif
endfunction

" Set one kind of highlight ('words', 'passive' or 'eprime') for the current
" buffer, leaving the others alone. Empty a:langs switches it off. Used by
" :WeaselEPrime and the v1 functions.
function! weaselwords#Set(kind, langs) abort
  let l:state = get(b:, 'weaselwords', s:Empty())
  let l:state[a:kind] = s:ResolveAll(a:kind, a:langs)
  let b:weaselwords = l:state
  call s:Build()
endfunction

" Highlight forms of 'to be' (E-Prime) in the current buffer, in addition to
" whatever else is highlighted. Empty a:langs means 'spelllang'.
function! weaselwords#EPrime(langs) abort
  let l:langs = s:LangsOrSpelllang(a:langs)
  if empty(s:ResolveAll('eprime', l:langs))
    call s:Warn('no E-Prime list for "' . l:langs . '"; available: '
          \ . join(weaselwords#Languages('eprime'), ', '))
    return
  endif
  call weaselwords#Set('eprime', l:langs)
endfunction

" Delete weasel words from lines a:line1 to a:line2. Only whole words are
" deleted, together with the whitespace that follows them.
function! weaselwords#Remove(line1, line2, langs) abort
  if empty(a:langs) && !empty(get(get(b:, 'weaselwords', {}), 'words', []))
    let l:words = b:weaselwords.words
  else
    let l:words = s:ResolveAll('words', s:LangsOrSpelllang(a:langs))
  endif
  if empty(l:words)
    call s:Warn('no word list for "' . s:LangsOrSpelllang(a:langs) . '"')
    return
  endif
  for l:pat in s:WordPatterns('words', l:words, 1)
    execute 'keeppatterns' a:line1 . ',' . a:line2 . 's/'
          \ . escape(l:pat . '\[ \t]\*', '/') . '//ge'
  endfor
endfunction

" Return the patterns used for the current buffer (for debugging and tests).
function! weaselwords#Patterns() abort
  return deepcopy(get(b:, 'weaselwords_patterns', []))
endfunction

function! s:Complete(kind, arglead) abort
  let l:head = matchstr(a:arglead, '^.*,')
  let l:tail = a:arglead[strlen(l:head) :]
  let l:langs = filter(weaselwords#Languages(a:kind), 'stridx(v:val, l:tail) == 0')
  return map(l:langs, 'l:head . v:val')
endfunction

function! weaselwords#Complete(arglead, cmdline, cursorpos) abort
  return s:Complete('words', a:arglead)
endfunction

function! weaselwords#CompleteEPrime(arglead, cmdline, cursorpos) abort
  return s:Complete('eprime', a:arglead)
endfunction

let &cpoptions = s:save_cpo
unlet s:save_cpo
