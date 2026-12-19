" weaselwords.vim - highlight weasel words, passive voice and E-Prime
" Maintainer: mo42
" License:    MIT (see LICENSE)

if exists('g:loaded_weaselwords') || &compatible || v:version < 800
  finish
endif
let g:loaded_weaselwords = 1

command! -nargs=? -bar -complete=customlist,weaselwords#Complete
      \ WeaselWords call weaselwords#Enable(<q-args>)
command! -bar WeaselWordsOff call weaselwords#Disable()
command! -nargs=? -bar -complete=customlist,weaselwords#Complete
      \ WeaselWordsToggle call weaselwords#Toggle(<q-args>)
command! -nargs=? -bar -range=% -complete=customlist,weaselwords#Complete
      \ WeaselWordsRemove call weaselwords#Remove(<line1>, <line2>, <q-args>)
command! -nargs=? -bar -complete=customlist,weaselwords#CompleteEPrime
      \ WeaselEPrime call weaselwords#EPrime(<q-args>)
command! -bar WeaselEPrimeOff call weaselwords#Set('eprime', '')

function! s:DefineHighlights() abort
  highlight default WeaselWord
        \ ctermfg=red ctermbg=white guifg=#282828 guibg=#cc241d
  highlight default WeaselPassive
        \ ctermfg=blue ctermbg=white guifg=#282828 guibg=#458588
  highlight default WeaselEPrime
        \ ctermfg=magenta ctermbg=white guifg=#282828 guibg=#b16286
endfunction

call s:DefineHighlights()

augroup weaselwords
  autocmd!
  " :colorscheme clears all highlight groups.
  autocmd ColorScheme * call s:DefineHighlights()
  " Matches belong to windows; keep them in step with the buffer shown.
  autocmd BufWinEnter,WinEnter *
        \ if exists('b:weaselwords_patterns') || exists('w:weaselwords_ids') |
        \   call weaselwords#Sync() |
        \ endif
  autocmd FileType *
        \ if index(get(g:, 'weaselwords_filetypes', []), &filetype) >= 0 |
        \   call weaselwords#Enable('', 1) |
        \ endif
augroup END

" Functions of version 1, kept for existing configurations.

function! HighlightWeaselWords(language) abort
  call weaselwords#Set('passive', '')
  call weaselwords#Set('words', a:language)
endfunction

function! HighlightPassive(language) abort
  call weaselwords#Set('passive', a:language)
endfunction

function! RemoveWords(language) abort
  call weaselwords#Remove(1, line('$'), a:language)
endfunction
