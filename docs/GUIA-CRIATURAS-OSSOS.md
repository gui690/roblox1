# Criaturas com ossos (teste com 4)

O código já reconhece esses modelos sozinho: quando a versão com ossos existe, ela entra no lugar da antiga.

| Arquivo | Criatura |
|---|---|
| `assets/models/ossos/lobo_ossos.glb` | Lobo |
| `assets/models/ossos/dragao_inferno_ossos.glb` | Dragão Infernal |
| `assets/models/ossos/coelho_ossos.glb` | Coelho |
| `assets/models/ossos/golem_magma_ossos.glb` | Golem de Magma |

1. No Studio, abra **Import 3D** e importe os 4 arquivos (um de cada vez), igual ao dragão.
2. Em `ReplicatedStorage > PetMeshes`, crie uma **Folder** chamada `ossos` e arraste os 4 Models para dentro dela.
   Não renomeie nada e não desfaça os Models (as juntas e os ossos ficam dentro deles).
3. Aperte **Play** e clique em **ADM → 🦴 Testar criaturas com ossos**: elas aparecem soltas no seu cercado.
   Se aparecer "Nenhum modelo com ossos", os Models não estão dentro de `ReplicatedStorage > PetMeshes`.
4. Botão direito na pasta `ossos` → **Save to File…** → `assets/PetMeshes/ossos.rbxm`.
5. Commit e push.

Para gerar de novo: `RIG=1 python assets/models/creatures_voxel.py -- <pasta> lobo,dragao_inferno,coelho,golem_magma`
