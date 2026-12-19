# Trava do build de release do Windows (APP-09).
# Enquanto restar o marcador da chave pública pendente em algum arquivo .dart
# de lib/, o build Release para aqui, antes de compilar o app: um instalador
# de envio nunca sai com a chave provisória.
# Chamado por windows/CMakeLists.txt com -DPASTA_LIB=... -DCONFIG=<config>.
if(NOT CONFIG STREQUAL "Release")
  return()
endif()
set(MARCADOR "CHAVE_PUBLICA_PENDENTE")
file(GLOB_RECURSE ARQUIVOS "${PASTA_LIB}/*.dart")
set(ACHADOS "")
foreach(ARQUIVO ${ARQUIVOS})
  file(STRINGS "${ARQUIVO}" LINHAS REGEX "${MARCADOR}")
  if(LINHAS)
    file(RELATIVE_PATH REL "${PASTA_LIB}/.." "${ARQUIVO}")
    list(APPEND ACHADOS "${REL}")
  endif()
endforeach()
if(ACHADOS)
  list(JOIN ACHADOS ", " LISTA)
  # Linha no formato de erro do MSBuild: aparece na saida normal do flutter build.
  message(STATUS "VNEXUS TV : error VNX001 : chave publica da atualizacao pendente (PAI-05) em ${LISTA}. Build de release do Windows bloqueado.")
  message(FATAL_ERROR
    "VNEXUS TV: build de release do Windows bloqueado. A chave publica da "
    "atualizacao ainda esta pendente (${MARCADOR}) em: ${LISTA}. Grave a chave "
    "publica Ed25519 e o chave_id do painel (PAI-05) em "
    "lib/data/atualizacao/chave_atualizacao.dart antes de gerar o instalador.")
endif()
