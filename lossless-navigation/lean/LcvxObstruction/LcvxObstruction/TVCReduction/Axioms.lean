import LcvxObstruction.TVCReduction.Final

/-! `#print axioms` for the TVC-1 reduction (not imported from the root). -/

open LcvxObstruction.TVC

-- R2 pointwise
#print axioms early_density_le
#print axioms late_density_le
-- R1 trajectory identities
#print axioms Wz_eq_f
#print axioms lateral_moments_zero
#print axioms coord_repr
#print axioms inner_bd_b
-- R0 regularity
#print axioms energy_bound
#print axioms integrableOn_Gacc
#print axioms tvcRegular
-- moments / bathtub
#print axioms sq_add_sq_integral_le
#print axioms bathtub_pointwise
#print axioms moment_pt
-- R3–R5
#print axioms density_le
#print axioms gain_le_of_contCert
#print axioms J0_eq
#print axioms zero_lateral_bound
#print axioms tvc1_model_contCert
#print axioms tvc1_model_contCert_ctrl
#print axioms tvc_gain_le
#print axioms tvc1_concrete
#print axioms tvc1_concrete_ctrl
