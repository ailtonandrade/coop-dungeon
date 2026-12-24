extends RefCounted
## Onde cada tipo de peça (look) vai no corpo quando a ficha não diz: a tabela de encaixes.
## A ficha do item pode trocar pelo dela ("Encaixe próprio" no editor de itens).

## Onde cada tipo vai no corpo: [osso, posição relativa ao osso com o corpo parado, rotação em graus].
## O corpo olha para +Z (frente) e +Y é para cima.
const MOUNTS := {
	"sword": ["Wrist.R", Vector3(0.0, -0.06, 0.04), Vector3(80, 0, 0)],
	"dagger": ["Wrist.R", Vector3(0.0, -0.06, 0.04), Vector3(80, 0, 0)],
	"axe": ["Wrist.R", Vector3(0.0, -0.06, 0.04), Vector3(80, 0, 0)],
	"hammer": ["Wrist.R", Vector3(0.0, -0.06, 0.04), Vector3(80, 0, 0)],
	# Armas de longe na mão direita, como pistola: as animações de tiro (Gun_Shoot, Run_Shoot,
	# Idle_Gun_Pointing) apontam o braço direito.
	"bow": ["Wrist.R", Vector3(0.0, -0.07, 0.03), Vector3(180, 0, 0)],
	"longbow": ["Wrist.R", Vector3(0.0, -0.07, 0.03), Vector3(180, 0, 0)],
	"crossbow": ["Wrist.R", Vector3(0.0, -0.07, 0.03), Vector3(180, 0, 0)],
	"pistol": ["Wrist.R", Vector3(0.0, -0.07, 0.03), Vector3(180, 0, 0)],
	"rifle": ["Wrist.R", Vector3(0.0, -0.07, 0.03), Vector3(180, 0, 0)],
	"shotgun": ["Wrist.R", Vector3(0.0, -0.07, 0.03), Vector3(180, 0, 0)],
	# Na pose de referência (Idle) o alto do crânio fica ~0,2 m acima do osso Head.
	"hood": ["Head", Vector3(0.0, 0.17, -0.01), Vector3.ZERO],
	"helmet": ["Head", Vector3(0.0, 0.17, -0.01), Vector3.ZERO],
	"hardhat": ["Head", Vector3(0.0, 0.17, -0.01), Vector3.ZERO],
	"gasmask": ["Head", Vector3(0.0, 0.08, 0.06), Vector3.ZERO],
	"riot": ["Head", Vector3(0.0, 0.17, -0.01), Vector3.ZERO],
	# Com modelo próprio (origem na altura da sobrancelha); o encaixe certo é o fitted_headgear.gd.
	"combat": ["Head", Vector3(0.0, 0.14, 0.01), Vector3.ZERO],
	"tactical": ["Head", Vector3(0.0, 0.14, 0.01), Vector3.ZERO],
	"assault": ["Head", Vector3(0.0, 0.14, 0.01), Vector3.ZERO],
	"cap": ["Head", Vector3(0.0, 0.14, 0.01), Vector3.ZERO],
	"beanie": ["Head", Vector3(0.0, 0.14, 0.01), Vector3.ZERO],
	"amulet": ["Neck", Vector3(0.0, -0.1, 0.13), Vector3.ZERO],
	# Chip e dispositivo de pulso têm montador próprio (implant.gd, wrist_device.gd), sob medida;
	# estes encaixes valem só para fichas com modelo próprio.
	"chip": ["Neck", Vector3(0.0, 0.0, -0.08), Vector3(0, 180, 0)],
	"wristdev": ["LowerArm.L", Vector3(0.0, 0.0, 0.0), Vector3.ZERO],
	"pouch": ["Hips", Vector3(0.2, -0.02, 0.0), Vector3.ZERO],
	"backpack": ["Chest", Vector3(0.0, 0.04, -0.22), Vector3.ZERO],
}
## Tipos que pintam uma malha do personagem (pelo fim do nome da malha no modelo). As armaduras
## de corpo (ARMOR_LOOKS) agora são peças presas nos ossos; sobra o mapa para fichas antigas.
const PAINTS := {}


## Encaixe no corpo [osso, posição, rotação]: o da ficha, se ligado, senão o padrão do tipo.
## Vazio = não vai preso no corpo (só pinta, ou nem aparece, como anel).
static func of(def: Dictionary) -> Array:
	if def.has("mount"):
		return def.mount
	var look: String = def.get("look", "")
	if MOUNTS.has(look) and not (def.has("model") and PAINTS.has(look) and look != "plate"):
		return MOUNTS[look]
	# Modelo próprio de peito/pernas/pés sem encaixe: vai no osso principal da parte.
	if def.has("model") and PAINTS.has(look):
		return {"vest": ["Chest", Vector3(0, 0, 0.02), Vector3.ZERO], "legs": ["Hips", Vector3(0, -0.2, 0), Vector3.ZERO],
				"boots": ["Foot.R", Vector3.ZERO, Vector3.ZERO]}[look]
	return []
