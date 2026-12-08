CREATE ROLE app_reservas LOGIN PASSWORD 'app_reservas_123';

REVOKE EXECUTE ON ALL FUNCTIONS IN SCHEMA public FROM PUBLIC;

GRANT EXECUTE ON FUNCTION
    tem_permissao,
    create_user, update_user, delete_user, view_all_user,
    create_recurso, update_recurso, delete_recurso, view_recursos,
    create_sala, update_sala, delete_sala, view_all_sala,
    create_agendamento, cancel_agendamento,
    view_agendamento_usuario, view_all_agendamento,
    taxa_ocupacao, refresh_ocupacao_mensal
TO app_reservas;

GRANT SELECT ON v_agenda_dia, v_reservas_usuario, mv_ocupacao_mensal TO app_reservas;
