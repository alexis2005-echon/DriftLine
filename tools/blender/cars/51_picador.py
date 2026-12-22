"""51 Picador — Lamborghini Gallardo 2005, orange mid-engine wedge, side intakes, engine-cover slats."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Huge twin angular lower front intakes flanking painted centre bridge
    mb.add_box((0.44, -2.065, 0.270), (0.44, 0.06, 0.160), "Grille_Dark", rot_euler=(0.0, 0.0, 0.22))
    mb.add_box((0.0, -2.03, 0.168), (1.52, 0.12, 0.028), paint, mirror_x=False)
    # Sharp dark side intake scoops ahead of rear wheels (flush proud on side panel)
    mb.add_box((0.946, 0.78, 0.505), (0.024, 0.28, 0.300), "Grille_Dark", rot_euler=(-0.14, 0.0, 0.0))
    mb.add_box((0.944, 0.96, 0.775), (0.022, 0.24, 0.048), "Grille_Dark")
    # Louvered dark engine-cover slats on high flat rear deck
    for i in range(5):
        yy = 1.06 + i * 0.145
        zz = 0.895 + i * 0.008
        mb.add_box((0.0, yy, zz), (0.78, 0.068, 0.024), "Grille_Dark", rot_euler=(0.08, 0.0, 0.0), mirror_x=False)
    # Sharp side rocker blades
    mb.add_box((0.922, 0.02, 0.175), (0.045, 1.84, 0.060), paint)
    # Rear lower black diffuser + quad exhaust tips
    mb.add_box((0.0, 2.11, 0.245), (1.42, 0.09, 0.145), "Grille_Dark", mirror_x=False)
    mb.add_disc((0.56, 2.16, 0.245), 1.0, 0.036, 8, "Rim", thickness=0.045)
    mb.add_disc((0.46, 2.16, 0.245), 1.0, 0.036, 8, "Rim", thickness=0.045)


SPEC = {
    "length": 4.300, "width": 1.900, "height": 1.165, "wheelbase": 2.560, "front_overhang": 0.880,
    "wheel_r": 0.332, "rim_r": 0.240, "tire_w": 0.255, "track_f": 1.62, "track_r": 1.64,
    "arch_r": 0.368, "arch_z": 0.340, "sill_z": 0.145,
    "wheel_sides": 16, "wheel_style": "5_spoke",
    "paint_hex": "E47C12", "paint_metallic": 0.36, "paint_roughness": 0.24,  # Arancio Borealis orange
    "rim_hex": "CED2D6", "rim_metallic": 0.72, "rim_roughness": 0.24,
    "fb_hw": 0.890, "fb_sweep": 0.22, "fb_pow": 1.75, "fb_belly": 0.018,
    "fb_z_bot": 0.155, "fb_z_mid": 0.360, "fb_z_top": 0.510, "fb_upper_cut": 0.42, "fb_upper_pull": 0.08,
    "rb_hw": 0.905, "rb_sweep": 0.10, "rb_pow": 2.00, "rb_belly": 0.014,
    "rb_z_bot": 0.215, "rb_z_mid": 0.545, "rb_z_top": 0.905, "rb_upper_cut": 0.76, "rb_upper_pull": 0.03,
    "a_foot_y": -1.040, "c_foot_y": 0.860, "no_b_pillar": True, "c_pillar_w": 0.245, "c_win_end_y": 0.620,
    "a_pillar_w": 0.062, "rail_drop": 0.036,
    "hood_crown": 0.008, "deck_crown": 0.010, "side_strip": False,
    "door_handle_ys": [0.360], "shut_line_ys": [-0.880, 0.520],
    "side_profile": [
        (-1.930, 0.155, 0.360, 0.510, 0.882, 0.922, 0.892),
        (-1.270, 0.148, 0.430, 0.665, 0.910, 0.946, 0.918),
        (-0.560, 0.145, 0.470, 0.745, 0.904, 0.942, 0.915),
        ( 0.420, 0.148, 0.505, 0.805, 0.908, 0.946, 0.920),
        ( 1.290, 0.168, 0.545, 0.878, 0.925, 0.958, 0.932),
        ( 2.050, 0.215, 0.545, 0.905, 0.900, 0.938, 0.912),
    ],
    # Low flat sharp wedge roofline
    "roof_pts": [
        (-0.220, 1.132, 0.635, -0.240, 1.158),
        ( 0.240, 1.140, 0.642,  0.240, 1.165),
        ( 0.680, 1.095, 0.628,  0.695, 1.122),
    ],
    # Exact light layout per prompt
    "headlights": {"kind": "twin_round", "u0": 0.54, "u1": 0.92, "z_bot": 0.410, "z_top": 0.500},
    "taillights": {"kind": "three_square_dots", "u0": 0.50, "u1": 0.94, "z_bot": 0.720, "z_top": 0.840},
    "cam_loc": (4.20, -4.35, 1.06), "cam_tgt": (0.0, -0.05, 0.50), "cam_lens": 45.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("51", "Picador", "Tier_A", SPEC, __file__)
