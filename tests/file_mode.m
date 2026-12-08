W "FILE-MODE-OK",!
S ^SYS("FM")="file-mode-wrote"
W "escrito:",$G(^SYS("FM")),!
K ^SYS("FM")
