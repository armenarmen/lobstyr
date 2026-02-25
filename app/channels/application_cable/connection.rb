module ApplicationCable
  class Connection < ActionCable::Connection::Base
    identified_by :authenticated_user

    def connect
      self.authenticated_user = find_verified_user
    end

    private

    def find_verified_user
      if verified_session?
        "authenticated"
      else
        reject_unauthorized_connection
      end
    end

    def verified_session?
      request.session[:authenticated] == true
    end
  end
end
