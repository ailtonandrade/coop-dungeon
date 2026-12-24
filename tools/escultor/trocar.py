"""Põe os modelos próprios no jogo: troca o arquivo antigo pelo novo em peças, fichas, mapas e scripts.
Uso: python tools/escultor/trocar.py [modelo...]   (sem nada: tudo o que já está em assets/proprios)
Rodar de novo não muda nada. Veículo ganha a colisão da própria malha (ver colisao.gd)."""
import re
import sys
from pathlib import Path

PROJECT = Path(__file__).resolve().parent.parent.parent
Z = 'res://assets/props/packs/Zombie/'
E, V, W, P = Z + 'Environment/glTF/', Z + 'Vehicles/glTF/', Z + 'Weapons/glTF/', 'res://assets/props/'
D = P + 'packs/DownTown/'
TABELA = {
    'barril': [E + 'Barrel.gltf', P + 'Barrel.glb'],
    'bloco': [E + 'CinderBlock.gltf', P + 'CinderBlock.glb'],
    'pneu_velho': [E + 'Wheel.gltf'],
    'pilha_de_pneus': [E + 'Wheels_Stack.gltf', P + 'Wheels_Stack.glb'],
    'saco_1': [E + 'TrashBag_1.gltf', P + 'TrashBag_1.glb'],
    'saco_2': [E + 'TrashBag_2.gltf'],
    'palete': [E + 'Pallet.gltf', P + 'Pallet.glb'],
    'palete_quebrado': [E + 'Pallet_Broken.gltf'],
    'cone': [E + 'TrafficCone_1.gltf', E + 'TrafficCone_2.gltf', P + 'TrafficCone_1.glb'],
    'barreira_de_placas': [E + 'TrafficBarrier_1.gltf'],
    'barreira_cavalete': [E + 'TrafficBarrier_2.gltf'],
    'barreira_plastica': [P + 'PlasticBarrier.glb'],
    'hidrante': [E + 'FireHydrant.gltf'],
    'tubos': [E + 'Pipes.gltf'],
    'sofa': [E + 'Couch.gltf'],
    'poste': [P + 'StreetLights.glb'],
    'conteiner_vermelho': [E + 'Container_Red.gltf', P + 'Container_Red.glb'],
    'conteiner_verde': [E + 'Container_Green.gltf'],
    'rua_reta': [E + 'Street_Straight.gltf'],
    'rua_rachada': [E + 'Street_Straight_Crack1.gltf'],
    'rua_buraco': [E + 'Street_Straight_Crack2.gltf'],
    'rua_t': [E + 'Street_T.gltf'],
    'seda_abandonado': [V + 'Vehicle_Sports.gltf'],
    'picape': [V + 'Vehicle_Pickup.gltf', V + 'Vehicle_Pickup_Armored.gltf', P + 'Vehicle_Pickup.glb'],
    'caminhao': [V + 'Vehicle_Truck.gltf', V + 'Vehicle_Truck_Armored.gltf'],
    'rifle_ferrolho': [W + 'Rifle.gltf'],
    'pistola': [W + 'Pistol.gltf'],
    'escopeta': [W + 'Shotgun.gltf'],
    'faca': [W + 'Knife.gltf'],
    'machado': [W + 'Axe.gltf'],
    'taco_farpado': [W + 'WoodenBat_Barbed.gltf'],
    'caixa_dagua': [E + 'WaterTower.gltf'],
    'placa_cidade_baixa': [E + 'TownSign.gltf'],
    'bau_verde': [P + 'Chest.glb'],
    'bau_vermelho': [E + 'Chest_Special.gltf'],
    'muro_reto': [D + 'Brick_Plain_3.gltf'],
    'muro_moldura': [D + 'Brick_Inset.gltf'],
    'coluna_rebocada': [D + 'Brick_Column_TrimBricks.gltf'],
    'coluna_tijolo': [D + 'Brick_Column_RedBricks.gltf'],
    'canto_topo': [D + 'Brick_CornerColumn_Top.gltf'],
    'canto_base': [D + 'Brick_CornerColumn_Bottom.gltf'],
    'canto_meio': [D + 'Brick_CornerColumn_Center.gltf'],
    'friso_tijolo': [D + 'Brick_Ornament_Horizontal.gltf'],
    'ar_condicionado': [D + 'Prop_ACUnit.gltf'],
    'balizador': [D + 'Prop_Bollard.gltf'],
    'ralo': [D + 'Prop_Drain.gltf'],
    'tampa_de_bueiro': [D + 'Prop_ManholeCover.gltf'],
    'canteiro': [D + 'Prop_Planter_Single.gltf'],
    'predio_baixo': [D + 'Building_Small_1.gltf'],
    'predio_medio': [D + 'Building_Medium_2_001.gltf'],
    'predio_alto': [D + 'Building_Large_2.gltf'],
    'piso_cimento': [D + 'Floor_4x4.gltf'],
}
COLISAO_PROPRIA = ('seda_abandonado', 'picape', 'caminhao', 'caixa_dagua', 'placa_cidade_baixa')
# Escala que a peça antiga precisava e a nova não: o modelo próprio já está em metros.
FICHAS = {'items/defs/rifle_de_caca.tres': {'model_scale': '0.92'}} | {
    f'items/defs/{f}.tres': {'model_scale': '1.0'} for f in ('pistola_9mm', 'escopeta', 'dagger', 'axe', 'hammer', 'sword')}
# Fichas que dividiam o mesmo modelo antigo e agora têm cada uma o seu.
PROPRIO_DA_FICHA = {'items/defs/sword.tres': ('faca', 'facao')}


def files():
    for top in ('world', 'items', 'levels', 'enemies', 'npc', 'props', 'player', 'core', 'quests', 'ui', 'tools'):
        root = PROJECT / top
        if root.exists():
            yield from (f for f in root.rglob('*') if f.suffix in ('.tscn', '.tres', '.gd') and 'escultor' not in f.parts)


def own_collision(text, model):
    """Tira as colisões copiadas da malha antiga e aponta a da malha nova."""
    if f'{model}_colisao.res' in text:
        return text
    text = re.sub(r'\[sub_resource type="ConcavePolygonShape3D"[^\n]*\]\ndata = [^\n]*\n\n?', '', text)
    text = re.sub(r'\[node name="Collision[2-9]"[^\n]*\]\n(?:[^\[\n][^\n]*\n)*\n?', '', text)
    text = re.sub(r'(\[node name="Collision"[^\n]*\]\n)(?:[^\[\n][^\n]*\n)*', r'\1shape = ExtResource("colisao")\n', text)
    link = f'[ext_resource type="Shape3D" path="res://assets/proprios/{model}_colisao.res" id="colisao"]\n'
    at = text.index('[ext_resource')
    return text[:at] + link + text[at:]


def main(wanted):
    ready = [m for m in (wanted or TABELA) if (PROJECT / 'assets/proprios' / f'{m}.tscn').exists()]
    count = {}
    for file in files():
        text = before = file.read_text(encoding='utf-8')
        for model in ready:
            hit = False
            for old in TABELA[model]:
                if old in text:
                    hit = True
                    # O uid gravado é do arquivo antigo.
                    text = re.sub(r'(\[ext_resource [^\]]*?) uid="[^"]*"([^\]]*?path="' + re.escape(old) + '")', r'\1\2', text)
                    text = text.replace(old, f'res://assets/proprios/{model}.tscn')
            if not hit:
                continue
            count[model] = count.get(model, 0) + 1
            if file.suffix == '.tscn' and 'prefabs' in file.parts:
                # O modelo novo já nasce no chão e centrado: sai o acerto de posição (peça com escala ou giro fica).
                text = re.sub(r'(\[node name="Modelo"[^\n]*\]\n)transform = Transform3D\(1, 0, 0, 0, 1, 0, 0, 0, 1, [^\n]*\n', r'\1', text)
                if model in COLISAO_PROPRIA:
                    text = own_collision(text, model)
        name = file.relative_to(PROJECT).as_posix()
        if text != before and name in PROPRIO_DA_FICHA:
            text = text.replace(*(f'proprios/{m}.tscn' for m in PROPRIO_DA_FICHA[name]))
        if text != before and name in FICHAS:
            for key, value in FICHAS[name].items():
                text = re.sub(rf'^{key} = .*$', f'{key} = {value}', text, flags=re.M)
        if text != before:
            file.write_text(text, encoding='utf-8', newline='\n')
    print('trocados:', count)
    print('faltam:', [m for m in TABELA if m not in ready])


if __name__ == '__main__':
    main(sys.argv[1:])
