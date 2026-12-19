scriptencoding utf-8

function! s:ByStart(a, b) abort
  return a:a[0] - a:b[0]
endfunction

" The pieces of a:text highlighted with a:group in the current buffer, with
" overlapping matches merged as they appear on screen.
function! s:Found(text, ...) abort
  let l:group = get(a:000, 0, 'WeaselWord')
  let l:ranges = []
  for [l:g, l:pat] in weaselwords#Patterns()
    if l:g !=# l:group
      continue
    endif
    let l:start = 0
    while 1
      let [l:str, l:from, l:to] = matchstrpos(a:text, l:pat, l:start)
      if l:from < 0
        break
      endif
      call add(l:ranges, [l:from, l:to])
      let l:start = l:to > l:from ? l:to : l:from + 1
    endwhile
  endfor
  let l:merged = []
  for l:r in sort(l:ranges, 's:ByStart')
    if !empty(l:merged) && l:r[0] <= l:merged[-1][1]
      let l:merged[-1][1] = max([l:merged[-1][1], l:r[1]])
    else
      call add(l:merged, copy(l:r))
    endif
  endfor
  return map(l:merged, 'a:text[v:val[0] : v:val[1] - 1]')
endfunction

function! s:WindowIds() abort
  return map(filter(getmatches(), 'v:val.group =~# ''^Weasel'''), 'v:val.id')
endfunction

function! s:Expected() abort
  return len(weaselwords#Patterns())
endfunction

function! Test_word_boundaries() abort
  WeaselWords en_us
  call assert_equal([], s:Found('every destiny nuclear abroad this island'))
  call assert_equal(['very', 'tiny', 'broad'], s:Found('very tiny broad'))
endfunction

function! Test_prefix_entries_match_inflections() abort
  WeaselWords en_us
  call assert_equal(['detail', 'aspect'], s:Found('detailed aspects'))
endfunction

function! Test_longest_entry_wins() abort
  WeaselWords en_us
  call assert_equal(['clearly'], s:Found('clearly'))
endfunction

function! Test_trailing_space_means_whole_word() abort
  WeaselWords en_us
  " 'even ' used to need a space after it; now line ends and punctuation work.
  call assert_equal(['Even', 'even', 'even'], s:Found("Even so. It is even\nnicer, even."))
  call assert_equal([], s:Found('evening event'))
endfunction

function! Test_entries_are_literal() abort
  WeaselWords de_de
  call assert_equal(['bzw.'], s:Found('bzw. bzwx'))
endfunction

function! Test_phrases_span_lines_and_apostrophes() abort
  WeaselWords en_us
  call assert_equal(["a\nlot"], s:Found("a\nlot"))
  call assert_equal(['it’s not rocket science'], s:Found('it’s not rocket science'))
  call assert_equal(['A LOT'], s:Found('A LOT'))
endfunction

function! Test_language_resolution() abort
  WeaselWords en
  call assert_equal(['en_us'], b:weaselwords.words)
  WeaselWords DE_20
  call assert_equal(['de_de'], b:weaselwords.words)
  WeaselWords en_us,de_de
  call assert_equal(['en_us', 'de_de'], b:weaselwords.words)
  call assert_equal(['very', 'eigentlich'], s:Found('very eigentlich'))
endfunction

function! Test_spelllang_is_default() abort
  setlocal spelllang=de
  WeaselWords
  call assert_equal(['de_de'], b:weaselwords.words)
endfunction

function! Test_unknown_language_changes_nothing() abort
  silent WeaselWords xx_yy
  call assert_false(exists('b:weaselwords'))
  call assert_equal([], s:WindowIds())
endfunction

function! Test_passive_english() abort
  WeaselWords en_us
  call assert_equal(['was ignored'], s:Found('The ball was ignored.', 'WeaselPassive'))
  call assert_equal(['is made'], s:Found('It is made here.', 'WeaselPassive'))
  call assert_equal(["were\nasked"], s:Found("we were\nasked", 'WeaselPassive'))
  call assert_equal([], s:Found('this used', 'WeaselPassive'))
endfunction

function! Test_passive_german_umlauts() abort
  WeaselWords de_de
  call assert_equal(['wurde geändert'], s:Found('Es wurde geändert.', 'WeaselPassive'))
endfunction

function! Test_passive_can_be_disabled() abort
  let g:weaselwords_passive = 0
  try
    WeaselWords en_us
    call assert_equal(['WeaselWord'], uniq(map(weaselwords#Patterns(), 'v:val[0]')))
  finally
    unlet g:weaselwords_passive
  endtry
endfunction

function! Test_off_and_toggle() abort
  WeaselWords en_us
  call assert_equal(s:Expected(), len(s:WindowIds()))
  WeaselWordsOff
  call assert_equal([], s:WindowIds())
  silent WeaselWordsToggle en_us
  call assert_equal(s:Expected(), len(s:WindowIds()))
  silent WeaselWordsToggle
  call assert_equal([], s:WindowIds())
endfunction

function! Test_reenabling_does_not_stack_matches() abort
  WeaselWords en_us
  WeaselWords en_us
  call HighlightPassive('en_us')
  call HighlightPassive('en_us')
  call assert_equal(s:Expected(), len(s:WindowIds()))
endfunction

function! Test_highlights_follow_the_buffer() abort
  WeaselWords en_us
  split
  call assert_equal(s:Expected(), len(s:WindowIds()), 'new split of the buffer')
  enew
  call assert_equal([], s:WindowIds(), 'other buffer in the window')
  buffer #
  call assert_equal(s:Expected(), len(s:WindowIds()), 'back to the buffer')
  call clearmatches()
  wincmd w
  wincmd w
  call assert_equal(s:Expected(), len(s:WindowIds()), 'restored after clearmatches()')
endfunction

function! Test_v1_functions() abort
  call HighlightWeaselWords('en_us')
  call HighlightPassive('en_us')
  call assert_equal(['WeaselWord', 'WeaselPassive'], uniq(map(weaselwords#Patterns(), 'v:val[0]')))
  " Order no longer matters.
  call HighlightPassive('en_us')
  call HighlightWeaselWords('en_us')
  call assert_equal(['WeaselWord'], uniq(map(weaselwords#Patterns(), 'v:val[0]')))
  call HighlightWeaselWords('')
  call assert_equal([], s:WindowIds())
endfunction

function! Test_remove() abort
  call setline(1, ['This is a very good idea, basically.', 'Every aspects count.'])
  WeaselWordsRemove en_us
  call assert_equal(['This is a good idea, .', 'Every aspects count.'], getline(1, '$'))
endfunction

function! Test_remove_range() abort
  call setline(1, ['very good', 'very good'])
  2WeaselWordsRemove en_us
  call assert_equal(['very good', 'good'], getline(1, '$'))
endfunction

function! Test_user_lists_extend_and_exclude() abort
  let l:dir = tempname()
  call mkdir(l:dir . '/weaselwords/passive', 'p')
  call writefile(['# my words', '!very', 'foobar'], l:dir . '/weaselwords/en_us.txt')
  call writefile(['lorem', 'ipsum'], l:dir . '/weaselwords/la_la.txt')
  let l:rtp = &runtimepath
  let &runtimepath = l:dir . ',' . &runtimepath
  try
    WeaselWords en_us
    call assert_equal(['foobar', 'tiny'], s:Found('very foobar tiny'))
    WeaselWords la
    call assert_equal(['lorem'], s:Found('lorem'))
    call assert_equal(['la_la'], weaselwords#Complete('la', '', 0))
    call assert_equal(['en_us,de_de'], weaselwords#Complete('en_us,de', '', 0))
  finally
    let &runtimepath = l:rtp
  endtry
endfunction

function! Test_filetype_autoenable() abort
  let g:weaselwords_filetypes = ['markdown']
  try
    setlocal spelllang=en_us
    setfiletype markdown
    call assert_equal(['en_us'], get(get(b:, 'weaselwords', {}), 'words', []))
  finally
    unlet g:weaselwords_filetypes
  endtry
endfunction

function! Test_bundled_lists_load() abort
  for l:lang in weaselwords#Languages('words')
    execute 'WeaselWords' l:lang
    call assert_true(len(weaselwords#Patterns()) >= 1, l:lang)
    " The pattern must compile.
    call assert_equal(-1, match('', weaselwords#Patterns()[0][1]), l:lang)
  endfor
endfunction

function! Test_eprime() abort
  WeaselEPrime en_us
  call assert_equal(['is', "isn't", 'it’s', 'been', "I'm", 'Was'],
        \ s:Found("This is it, isn't it? it’s been fine. I'm sure. Was it?", 'WeaselEPrime'))
  call assert_equal([], s:Found('island this beings bee Isabel', 'WeaselEPrime'))
endfunction

function! Test_copula_is_eprime_not_weasel() abort
  WeaselWords en_us
  call assert_equal([], s:Found('I am sure they are, it is, it was, we were'))
endfunction

function! Test_eprime_is_independent() abort
  WeaselWords en_us
  WeaselEPrime
  call assert_equal(['WeaselWord', 'WeaselPassive', 'WeaselEPrime'],
        \ uniq(map(weaselwords#Patterns(), 'v:val[0]')))
  WeaselEPrimeOff
  call assert_equal(['WeaselWord', 'WeaselPassive'],
        \ uniq(map(weaselwords#Patterns(), 'v:val[0]')))
  WeaselEPrime
  WeaselWordsOff
  call assert_equal([], s:WindowIds())
endfunction

function! Test_eprime_only() abort
  setlocal spelllang=en
  WeaselEPrime
  call assert_equal(['WeaselEPrime'], uniq(map(weaselwords#Patterns(), 'v:val[0]')))
  call assert_equal(s:Expected(), len(s:WindowIds()))
  silent WeaselEPrime de_de
  call assert_equal(['WeaselEPrime'], uniq(map(weaselwords#Patterns(), 'v:val[0]')),
        \ 'unknown language leaves E-Prime on')
endfunction

function! Test_eprime_option() abort
  let g:weaselwords_eprime = 1
  try
    WeaselWords en_us
    call assert_equal(['WeaselWord', 'WeaselPassive', 'WeaselEPrime'],
          \ uniq(map(weaselwords#Patterns(), 'v:val[0]')))
    WeaselWords de_de
    call assert_equal(['WeaselWord', 'WeaselPassive'],
          \ uniq(map(weaselwords#Patterns(), 'v:val[0]')))
  finally
    unlet g:weaselwords_eprime
  endtry
endfunction
